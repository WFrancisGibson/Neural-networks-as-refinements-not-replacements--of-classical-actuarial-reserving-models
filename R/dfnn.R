nn_optimizer <- function(param) {
  lr <- param$learning_rate
  switch(param$optimizer,
         sgd = optimizer_sgd(learning_rate = lr),
         sgd_momentum = optimizer_sgd(learning_rate = lr,
                                      momentum = param$momentum),
         sgd_nesterov = optimizer_sgd(learning_rate = lr,
                                      momentum = param$momentum,
                                      nesterov = TRUE),
         adagrad = optimizer_adagrad(learning_rate = lr),
         adadelta = optimizer_adadelta(learning_rate = lr),
         rmsprop = optimizer_rmsprop(learning_rate = lr),
         adam = optimizer_adam(learning_rate = lr),
         adamw = optimizer_adam_w(learning_rate = lr),
         adamax = optimizer_adamax(learning_rate = lr),
         nadam = optimizer_nadam(learning_rate = lr))
}

dfnn_model <- function(d, q, param, f_start = NULL) {
  clear_session()
  set_random_seed(param$seed)
  features <- layer_input(shape = c(d), name = "Features")
  volumes <- layer_input(shape = c(1), name = "Volumes")
  dropout <- if (is.null(param$dropout)) 0 else param$dropout
  net <- features
  for (k in seq_along(q)) {
    net <- net %>% layer_dense(units = q[k],
                               activation = param$activation,
                               name = paste0("hidden", k))
    if (dropout > 0) {
      net <- net %>% layer_dropout(rate = dropout,
                                   name = paste0("dropout", k))
    }
  }
  net <- net %>%
    layer_dense(units = 1, activation = "exponential", name = "CL_factor")
  offset <- volumes %>%
    layer_dense(units = 1,
                activation = "linear",
                use_bias = FALSE,
                trainable = FALSE,
                kernel_initializer = "ones",
                name = "Offset")
  response <- list(net, offset) %>% layer_multiply(name = "Response")
  model <- keras_model(inputs = list(features, volumes), outputs = response)
  if (!is.null(f_start)) {
    get_layer(model, "CL_factor") %>%
      set_weights(list(matrix(0, q[length(q)], 1), array(log(f_start))))
  }
  model %>% compile(loss = "mse", optimizer = nn_optimizer(param))
  model
}

dfnn_fit <- function(x,
                     y,
                     w,
                     x_new,
                     q,
                     param,
                     f_start = NULL) {
  t_build <- Sys.time()
  model <- dfnn_model(ncol(x), q, param, f_start)
  n <- length(y)
  train <- seq_len(floor(n * (1 - param$validation_split)))
  vali <- setdiff(seq_len(n), train)
  start <- get_weights(model)
  mu_start <- predict(model,
                      list(x[vali, ], w[vali, , drop = FALSE]),
                      batch_size = 1e5,
                      verbose = 0)
  t_epoch <- Sys.time()
  callbacks <- list(callback_lambda(on_epoch_end = function(epoch, logs) {
    t_epoch <<- c(t_epoch, Sys.time())
    NULL
  }))
  if (param$early_stop) {
    callbacks <- c(callbacks,
                   list(callback_early_stopping(monitor = "val_loss",
                                                patience = param$patience,
                                                restore_best_weights = TRUE)))
  }
  t0 <- t_epoch
  history <- model %>% fit(list(x, w),
                           as.matrix(y),
                           epochs = param$epochs,
                           batch_size = param$batch_size,
                           validation_split = param$validation_split,
                           callbacks = callbacks,
                           verbose = 0,
                           view_metrics = FALSE)
  t1 <- Sys.time()
  callbacks <- NULL
  val_loss <- history$metrics$val_loss
  epochs_used <- if (param$early_stop) max(which.min(val_loss), 1L) else
    length(val_loss)
  if (param$early_stop && !is.null(f_start) &&
        min(val_loss, na.rm = TRUE) >= mean((y[vali] - mu_start)^2)) {
    set_weights(model, start)
    epochs_used <- 0
  }
  mu <- predict(model, list(x, w), batch_size = 1e5, verbose = 0)[, 1]
  f_new <- predict(model,
                   list(x_new, matrix(1, nrow(x_new), 1)),
                   batch_size = 1e5,
                   verbose = 0)[, 1]
  res2 <- (y - mu)^2
  list(model = model,
       history = data.frame(epoch = seq_along(val_loss),
                            loss = history$metrics$loss,
                            val_loss = val_loss,
                            time = as.numeric(diff(t_epoch), units = "secs")),
       run_time = as.numeric(t1 - t0, units = "secs"),
       time_build = as.numeric(t0 - t_build, units = "secs"),
       time_predict = as.numeric(Sys.time() - t1, units = "secs"),
       epochs_run = length(val_loss),
       epochs_used = epochs_used,
       n_par = count_params(model) - count_params(get_layer(model, "Offset")),
       loss = sum(res2),
       loss_train = sum(res2[train]),
       loss_vali = sum(res2[vali]),
       f_learn = mu / w[, 1],
       f_new = f_new)
}

dfnn_initialisations <- function(dfnn_cfg) {
  list(random_initialisation = c(dfnn_cfg$random_initialisation,
                                 prefix = "random_initialisation_"),
       cl_initialisation = c(modifyList(dfnn_cfg$random_initialisation,
                                        dfnn_cfg$cl_initialisation),
                             prefix = "cl_initialisation_"))
}

dfnn_runs <- function(dfnn_cfg, seed) {
  param <- list(activation = dfnn_cfg$model$activation,
                optimizer = "rmsprop",
                learning_rate = dfnn_cfg$training$learning_rate,
                epochs = dfnn_cfg$training$epochs,
                batch_size = dfnn_cfg$training$batch_size,
                validation_split = dfnn_cfg$training$validation_split,
                early_stop = FALSE,
                patience = dfnn_cfg$early_stopping$patience,
                seed = seed)
  param_early <- modifyList(param,
                            list(optimizer = "adam",
                                 early_stop = TRUE,
                                 epochs = dfnn_cfg$early_stopping$max_epochs))
  runs <- list(variant_4_adam = list(q = dfnn_cfg$model$q,
                                     param = param_early,
                                     cl_initialisation = TRUE,
                                     part = "main"))
  variant <- list(variant_1 = list(param = param, cl_initialisation = FALSE),
                  variant_2 = list(param = param_early,
                                   cl_initialisation = FALSE),
                  variant_3 = list(param = param, cl_initialisation = TRUE),
                  variant_4 = list(param = param_early,
                                   cl_initialisation = TRUE))
  inits <- dfnn_initialisations(dfnn_cfg)
  for (g in names(inits)) {
    init_cfg <- inits[[g]]
    for (s in seed + seq_len(init_cfg$seeds) - 1) {
      for (h in init_cfg$hidden) {
        for (o in init_cfg$optimizers) {
          for (v in init_cfg$variants) {
            p <- modifyList(variant[[v]]$param,
                            list(optimizer = o,
                                 learning_rate = init_cfg$learning_rate[[o]],
                                 momentum = init_cfg$momentum,
                                 seed = s))
            run_name <- paste0(init_cfg$prefix, paste(h, collapse = "-"), "_",
                               o, "_", v, "_s", s)
            runs[[run_name]] <- list(
              q = h,
              param = p,
              cl_initialisation = variant[[v]]$cl_initialisation,
              part = g
            )
          }
        }
      }
    }
  }
  runs
}

dfnn_grid_runs <- function(dfnn_cfg, seed) {
  inits <- dfnn_initialisations(dfnn_cfg)
  rbindlist(lapply(names(inits), function(g) {
    init_cfg <- inits[[g]]
    runs <- CJ(part = g,
               hidden = sapply(init_cfg$hidden, paste, collapse = "-"),
               optimizer = init_cfg$optimizers,
               variant = init_cfg$variants,
               seed = seed + seq_len(init_cfg$seeds) - 1,
               sorted = FALSE)
    runs$learning_rate <- unname(unlist(init_cfg$learning_rate)[runs$optimizer])
    runs$block <- ceiling((runs$seed - seed + 1) / init_cfg$nagging)
    runs$run <- paste0(init_cfg$prefix, runs$hidden, "_", runs$optimizer, "_",
                       runs$variant, "_s", runs$seed)
    runs
  }))
}

dfnn_run_fit <- function(cum,
                         x,
                         learn_rows,
                         x_new,
                         run,
                         units,
                         model_prefix = NULL,
                         fit = dfnn_fit) {
  fits <- list()
  for (j in seq_along(learn_rows)) {
    r <- learn_rows[[j]]
    c_prev <- cum[r, j] / units
    y <- cum[r, j + 1] / units / sqrt(c_prev)
    w <- matrix(sqrt(c_prev), ncol = 1)
    f_start <- NULL
    if (run$cl_initialisation) {
      train <- seq_len(floor(length(r) * (1 - run$param$validation_split)))
      f_start <- sum(cum[r[train], j + 1]) / sum(cum[r[train], j])
    }
    fit_j <- fit(x[r, , drop = FALSE], y, w, x_new, run$q, run$param, f_start)
    if (!is.null(model_prefix)) {
      save_model(fit_j$model,
                 paste0(model_prefix, "_j", j, ".keras"),
                 overwrite = TRUE)
    }
    fit_j$model <- NULL
    for (k in c("loss", "loss_train", "loss_vali")) {
      fit_j[[k]] <- units * fit_j[[k]]
    }
    fits[[j]] <- fit_j
  }
  fits
}

dfnn_balance <- function(run, cum, x_id, learn_rows) {
  run$run <- "variant_4_adam_balance_correction"
  for (j in seq_along(learn_rows)) {
    fit <- run$fits[[j]]
    r <- learn_rows[[j]]
    c_prev <- cum[r, j]
    train <- seq_len(floor(length(r) * (1 - run$param$validation_split)))
    fit$balance <- sum(cum[r[train], j + 1]) /
      sum(run$f_x[x_id[r[train]], j] * c_prev[train])
    run$f_x[, j] <- fit$balance * run$f_x[, j]
    res2 <- (cum[r, j + 1] - run$f_x[x_id[r], j] * c_prev)^2 / c_prev
    fit$loss <- sum(res2)
    fit$loss_train <- sum(res2[train])
    fit$loss_vali <- sum(res2[-train])
    run$fits[[j]] <- fit
  }
  run
}

dfnn_zero_claim_factors <- function(cum, ay, vol, i, g_pooled = NULL) {
  n_ay <- nrow(vol)
  m <- n_ay - i
  dev <- m:(n_ay - 2)
  zero <- ay < i & cum[, m + 1] <= 0
  num <- den <- rep(0, length(dev))
  num[1] <- sum(cum[zero, m + 2])
  den[1] <- sum(vol[seq_len(i - 1), m + 1])
  for (h in seq_along(dev)[-1]) {
    k <- zero & ay <= n_ay - dev[h] - 1
    num[h] <- sum(cum[k, dev[h] + 2])
    den[h] <- sum(cum[k, dev[h] + 1])
  }
  g <- ifelse(num == 0 & den == 0, 1, num / den)
  pooled <- num > 0 & den == 0
  if (!is.null(g_pooled)) g[pooled] <- g_pooled[pooled]
  list(factors = data.frame(i = i,
                            j = dev,
                            num = num,
                            den = den,
                            g = g,
                            pooled = pooled),
       ultimate = if (g[1] == 0) 0 else unname(vol[i, m + 1]) * prod(g))
}

dfnn_zero_claim_features <- function(cum, ay, lob) {
  n_ay <- ncol(cum)
  n_lob <- max(lob)
  lob_rows <- lapply(seq_len(n_lob), function(l) which(lob == l))
  vol <- lapply(lob_rows, function(r) rowsum(cum[r, ], ay[r]))
  factors <- NULL
  for (l in seq_len(n_lob)) {
    r <- lob_rows[[l]]
    for (i in 2:n_ay) {
      z <- dfnn_zero_claim_factors(cum[r, ], ay[r], vol[[l]], i)
      factors <- rbind(factors, data.frame(LoB = l, z$factors))
    }
  }
  if (n_lob > 1) {
    pool <- aggregate(cbind(num, den) ~ j + i, factors, sum)
  } else {
    pool <- aggregate(cbind(num, den) ~ j,
                      factors[factors$j > n_ay - factors$i, ],
                      sum)
  }
  ult_zero <- matrix(0, n_lob, n_ay)
  factors <- NULL
  for (l in seq_len(n_lob)) {
    r <- lob_rows[[l]]
    for (i in 2:n_ay) {
      p <- if (n_lob > 1) pool[pool$i == i, ] else
        pool[match((n_ay - i):(n_ay - 2), pool$j), ]
      z <- dfnn_zero_claim_factors(cum[r, ],
                                   ay[r],
                                   vol[[l]],
                                   i,
                                   p$num / p$den)
      factors <- rbind(factors, data.frame(LoB = l, z$factors))
      ult_zero[l, i] <- z$ultimate
    }
  }
  factors$pooled_over <- ifelse(factors$pooled,
                                if (n_lob > 1) "LoB" else "accident years",
                                NA)
  list(factors = factors, ult_zero = ult_zero)
}

dfnn_reserves <- function(lob, ay, c_diag, f_prod, ult_zero) {
  cells <- data.table(LoB = lob,
                      i = ay,
                      part1 = ifelse(c_diag > 0, c_diag * (f_prod - 1), 0),
                      zero_diag = ifelse(c_diag > 0, 0, c_diag))
  res <- cells[, .(part1 = sum(part1), zero_diag = sum(zero_diag)),
               keyby = .(LoB, i)]
  res$part2 <- ult_zero[cbind(res$LoB, res$i)] - res$zero_diag
  res$reserve <- res$part1 + res$part2
  stopifnot(all(is.finite(res$reserve)))
  res
}

dfcl_fit <- function(cum) {
  n <- nrow(cum)
  tri <- as.triangle(upper_triangle(unname(cum)))
  dfcl <- MackChainLadder(tri, est.sigma = "Mack")
  latest <- as.numeric(getLatestCumulative(tri))
  list(by_origin = reserves_table(latest,
                                  ibnr = as.numeric(dfcl$FullTriangle[, n]) -
                                    latest,
                                  se = as.numeric(dfcl$Mack.S.E[, n]),
                                  true = cum[, n] - latest),
       total_se = unname(dfcl$Total.Mack.S.E))
}

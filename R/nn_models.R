bccnn_model <- function(ccodp, param) {
  n <- length(ccodp$alpha)
  q0 <- param$hidden
  clear_session()
  set_random_seed(param$seed)
  accyear <- layer_input(shape = c(1), dtype = "int32", name = "AccYear")
  devyear <- layer_input(shape = c(1), dtype = "int32", name = "DevYear")
  ay_embed <- accyear %>%
    layer_embedding(input_dim = n, output_dim = 1,
                    trainable = param$trainable,
                    name = "AY_embed") %>%
    layer_flatten(name = "AY_flat")
  dy_embed <- devyear %>%
    layer_embedding(input_dim = n, output_dim = 1,
                    trainable = param$trainable,
                    name = "DY_embed") %>%
    layer_flatten(name = "DY_flat")
  cc0 <- list(ay_embed, dy_embed) %>% layer_add(name = "CC0")
  nn0 <- list(ay_embed, dy_embed) %>% layer_concatenate(name = "concate0")
  for (k in seq_along(q0)) {
    nn0 <- nn0 %>%
      layer_dense(units = q0[k],
                  activation = param$activation,
                  name = paste0("hidden", k)) %>%
      layer_dropout(rate = param$dropout,
                    name = paste0("dropout", k))
  }
  response <- list(cc0, nn0) %>%
    layer_concatenate(name = "concate1") %>%
    layer_dense(units = 1,
                activation = "exponential",
                name = "Response")
  model <- keras_model(inputs = list(accyear, devyear), outputs = response)
  get_layer(model, "AY_embed") %>% set_weights(list(as.matrix(ccodp$alpha)))
  get_layer(model, "DY_embed") %>% set_weights(list(as.matrix(ccodp$beta)))
  get_layer(model, "Response") %>%
    set_weights(list(as.matrix(c(1, rep(0, q0[length(q0)]))),
                     array(ccodp$intercept)))
  model %>% compile(loss = "poisson", optimizer = nn_optimizer(param))
  model
}

bccnn_fit <- function(ccodp, epochs, param, track) {
  y <- ccodp$y
  cells <- ccodp$cells
  n <- nrow(y)
  x_all <- list(as.matrix(as.vector(row(y)) - 1L),
                as.matrix(as.vector(col(y)) - 1L))
  x_fit <- list(as.matrix(row(y)[cells] - 1L),
                as.matrix(col(y)[cells] - 1L))
  y_fit <- as.matrix(y[cells])
  t0 <- Sys.time()
  model <- bccnn_model(ccodp, param)
  time_build <- as.numeric(Sys.time() - t0, units = "secs")
  mu_hat <- function() {
    matrix(model$predict_on_batch(x_all),
           n,
           n,
           dimnames = list(origin = 1:n, dev = 1:n))
  }
  step_start <- Sys.time()
  mu_path <- list(mu_hat())
  loss <- NA
  time <- NA_real_
  time_predict <- as.numeric(Sys.time() - step_start, units = "secs")
  after_step <- callback_lambda(
    on_epoch_begin = function(epoch, logs) {
      step_start <<- Sys.time()
    },
    on_epoch_end = function(epoch, logs) {
      step_end <- Sys.time()
      mu_path[[length(mu_path) + 1]] <<- mu_hat()
      predict_end <- Sys.time()
      loss[length(loss) + 1] <<- logs$loss
      time[length(time) + 1] <<-
        as.numeric(step_end - step_start, units = "secs")
      time_predict[length(time_predict) + 1] <<-
        as.numeric(predict_end - step_end, units = "secs")
    }
  )
  batch_size <- if (is.null(param$batch_size)) nrow(y_fit) else
    param$batch_size
  fit_start <- Sys.time()
  if (epochs > 0) {
    model %>% fit(x_fit, y_fit,
                  epochs = as.integer(epochs),
                  batch_size = batch_size,
                  callbacks = list(after_step),
                  verbose = 0,
                  view_metrics = FALSE)
  }
  time_fit <- as.numeric(Sys.time() - fit_start, units = "secs")
  after_step <- NULL
  history <- data.frame(epoch = seq_along(mu_path) - 1,
                        train_dropout = keras_to_deviance(loss, y_fit))
  scored <- c(list(train = ifelse(cells, y, NA)), track)
  for (k in names(scored)) {
    history[[k]] <- sapply(mu_path, poisson_deviance, y = scored[[k]])
  }
  for (k in names(track)) {
    obs <- !is.na(track[[k]])
    history[[paste0(k, "_pred")]] <- sapply(mu_path, function(mu) sum(mu[obs]))
  }
  history$time <- time
  history$time_predict <- time_predict
  mu <- mu_hat()
  list(model = model,
       mu = mu,
       history = history,
       mu_path = mu_path,
       time = c(build = time_build,
                fit = time_fit,
                total = as.numeric(Sys.time() - t0, units = "secs")))
}

epoch_time <- function(partition, fit, history) {
  data.frame(partition = partition,
             fit = fit,
             history[c("epoch", "time", "time_predict")])
}

epoch_ms <- function(x) {
  x$time <- as.integer(round(1000 * x$time))
  x$time_predict <- as.integer(round(1000 * x$time_predict))
  x
}

epoch_blocks <- function(x, size) {
  x$block <- ceiling(x$epoch / size)
  blocks <- aggregate(1000 * x[c("time", "time_predict")],
                      x[c("block", "steps", "fit", "partition")],
                      mean)
  blocks$time <- round(blocks$time, 2)
  blocks$time_predict <- round(blocks$time_predict, 2)
  blocks[c("partition", "fit", "steps", "block", "time", "time_predict")]
}

fixed_steps <- function(best_epoch, to) {
  to * floor(best_epoch / to + 0.5)
}

stopping_steps <- function(vali, stop_cfg, fixed) {
  n <- length(vali)
  w <- stop_cfg$window
  window_sum <- as.numeric(filter(vali, rep(1, w), sides = 2))
  window_sum[!is.finite(window_sum)] <- NA
  moving_average <- if (all(is.na(window_sum))) 0 else
    which.min(window_sum) - 1
  finite <- ifelse(is.finite(vali), vali, Inf)
  low <- which(c(TRUE, finite[-1] < cummin(finite)[-n]))
  stopped <- which(diff(low) > stop_cfg$patience)
  patience <- low[c(stopped, length(low))[1]] - 1
  c(fixed = fixed,
    moving_average = moving_average,
    patience = patience)[unlist(stop_cfg$rules)]
}

bccnn_bootstrap <- function(y_boot, b, cells, epochs, param) {
  refits <- lapply(b, function(k) {
    param$seed <- param$seed + k
    t0 <- Sys.time()
    nn <- bccnn_fit(ccodp_fit(y_boot[[k]], cells), epochs, param,
                    track = list())
    list(reserve = rowSums(lower_triangle(nn$mu), na.rm = TRUE),
         time = as.numeric(Sys.time() - t0, units = "secs"),
         time_fit = nn$time[["fit"]])
  })
  list(reserves = t(sapply(refits, `[[`, "reserve")),
       time = sapply(refits, `[[`, "time"),
       time_fit = sapply(refits, `[[`, "time_fit"))
}

rolling_origin_fit <- function(parts, truth, param, max_epochs, final_fit) {
  summary <- NULL
  final <- NULL
  mu_test <- list()
  times <- NULL
  for (k in seq_along(parts)) {
    part <- parts[[k]]
    lab <- if (part$final) "final" else as.character(k)
    ccodp <- ccodp_fit(part$y, cells = part$train)
    track <- list(vali = ifelse(part$vali, part$y, NA))
    if (part$final) track$truth <- truth else track$test <- part$test
    nn <- bccnn_fit(ccodp, max_epochs, param, track = track)
    h <- nn$history
    times <- rbind(times, epoch_time(lab, "early_stop", h))
    best <- h$epoch[which.min(h$vali)]
    res <- data.frame(partition = lab,
                      origin = part$origin,
                      n_train = sum(part$train),
                      n_vali = sum(part$vali),
                      n_test = sum(!is.na(part$test)),
                      best_epoch = best,
                      test_actual = NA,
                      test_ccODP = NA,
                      test_ccODP_train = NA,
                      test_bCCNN = NA,
                      test_loss_ccODP = NA,
                      test_loss_ccODP_train = NA,
                      test_loss_bCCNN = NA,
                      time_build = nn$time[["build"]],
                      time_early_stop = nn$time[["fit"]],
                      time_refit = NA)
    if (part$final) {
      final <- list(history = h, best_epoch = best, mu_path = nn$mu_path)
    } else {
      cl <- ccodp_fit(part$y)
      if (final_fit == "refit") {
        nn_test <- bccnn_fit(cl,
                             best,
                             param,
                             track = list(test = part$test))
        h_test <- tail(nn_test$history, 1)
        mu_test[[k]] <- nn_test$mu
        times <- rbind(times, epoch_time(lab, "refit", nn_test$history))
        res$time_refit <- nn_test$time[["fit"]]
      } else {
        h_test <- h[h$epoch == best, ]
        mu_test[[k]] <- nn$mu_path[[best + 1]]
      }
      res$test_actual <- sum(part$test, na.rm = TRUE)
      res$test_ccODP <- sum(cl$mu[!is.na(part$test)])
      res$test_ccODP_train <- h$test_pred[h$epoch == 0]
      res$test_bCCNN <- h_test$test_pred
      res$test_loss_ccODP <- poisson_deviance(part$test, cl$mu)
      res$test_loss_ccODP_train <- h$test[h$epoch == 0]
      res$test_loss_bCCNN <- h_test$test
    }
    summary <- rbind(summary, res)
  }
  list(summary = summary,
       final = final,
       mu_test = mu_test,
       epoch_time = times,
       time_fit = sum(summary$time_early_stop, summary$time_refit,
                      na.rm = TRUE))
}

rolling_origin_rules <- function(parts,
                                 truth,
                                 param,
                                 stop_cfg,
                                 fixed,
                                 final_fit) {
  summary <- NULL
  mu <- list()
  mu_test <- list()
  history <- NULL
  times <- NULL
  time_fit <- 0
  for (k in seq_along(parts)) {
    part <- parts[[k]]
    lab <- if (part$final) "final" else as.character(k)
    ccodp <- ccodp_fit(part$y, cells = part$train)
    track <- list(vali = ifelse(part$vali, part$y, NA))
    if (part$final) track$truth <- truth else track$test <- part$test
    nn <- bccnn_fit(ccodp, stop_cfg$max_epochs, param, track = track)
    h <- nn$history
    if (part$final) history <- h
    times <- rbind(times,
                   data.frame(steps = stop_cfg$max_epochs,
                              epoch_time(lab, "early_stop", h)))
    time_fit <- time_fit + nn$time[["fit"]]
    steps <- stopping_steps(h$vali, stop_cfg, fixed)
    cl <- ccodp_fit(part$y)
    h_cl <- if (!part$final) {
      data.frame(test = poisson_deviance(part$test, cl$mu),
                 test_pred = sum(cl$mu[!is.na(part$test)]))
    }
    nets <- list()
    for (s in unique(steps)) {
      if (final_fit == "partition") {
        net <- list(mu = nn$mu_path[[s + 1]], h = h[h$epoch == s, ], time = NA)
      } else if (s == 0) {
        net <- list(mu = cl$mu, h = h_cl, time = NA)
      } else {
        nn_s <- bccnn_fit(cl,
                          s,
                          param,
                          track = if (part$final) list() else
                            list(test = part$test))
        net <- list(mu = nn_s$mu,
                    h = tail(nn_s$history, 1),
                    time = nn_s$time[["fit"]])
        times <- rbind(times,
                       data.frame(steps = s,
                                  epoch_time(lab, "refit", nn_s$history)))
        time_fit <- time_fit + net$time
      }
      nets[[as.character(s)]] <- net
    }
    for (r in names(steps)) {
      net <- nets[[as.character(steps[[r]])]]
      res <- data.frame(rule = r,
                        partition = lab,
                        origin = part$origin,
                        n_train = sum(part$train),
                        n_vali = sum(part$vali),
                        n_test = sum(!is.na(part$test)),
                        steps = steps[[r]],
                        test_actual = NA,
                        test_ccODP = NA,
                        test_ccODP_train = NA,
                        test_bCCNN = NA,
                        test_loss_ccODP = NA,
                        test_loss_ccODP_train = NA,
                        test_loss_bCCNN = NA,
                        time_build = nn$time[["build"]],
                        time_early_stop = nn$time[["fit"]],
                        time_refit = net$time)
      if (part$final) {
        mu[[r]] <- net$mu
      } else {
        mu_test[[r]] <- c(mu_test[[r]], list(net$mu))
        res$test_actual <- sum(part$test, na.rm = TRUE)
        res$test_ccODP <- h_cl$test_pred
        res$test_ccODP_train <- h$test_pred[h$epoch == 0]
        res$test_bCCNN <- net$h$test_pred
        res$test_loss_ccODP <- h_cl$test
        res$test_loss_ccODP_train <- h$test[h$epoch == 0]
        res$test_loss_bCCNN <- net$h$test
      }
      summary <- rbind(summary, res)
    }
  }
  list(summary = summary,
       mu = mu,
       mu_test = mu_test,
       history = history,
       epoch_time = times,
       time_fit = time_fit)
}

bccnn_grid_runs <- function(grid_cfg, seed) {
  seeds <- seed + seq_len(grid_cfg$seeds) - 1
  runs <- list()
  for (h in grid_cfg$hidden) {
    for (a in grid_cfg$activation) {
      for (dr in grid_cfg$dropout) {
        for (o in grid_cfg$optimizers) {
          for (b in grid_cfg$batch_size) {
            for (s in seeds) {
              run_name <- paste0("grid_", paste(h, collapse = "-"), "_", a,
                                 "_d", dr, "_", o,
                                 "_b", if (b > 0) b else "full", "_s", s)
              runs[[run_name]] <- list(
                hidden = h,
                activation = a,
                dropout = dr,
                trainable = FALSE,
                optimizer = o,
                learning_rate = grid_cfg$learning_rate[[o]],
                momentum = grid_cfg$momentum,
                batch_size = if (b > 0) b,
                seed = s
              )
            }
          }
        }
      }
    }
  }
  runs
}

bccnn_scores <- function(mu, mu_test, y, truth, parts) {
  test_loss <- sapply(seq_along(mu_test), function(k) {
    poisson_deviance(parts[[k]]$test, mu_test[[k]])
  })
  n_test <- sapply(seq_along(mu_test), function(k) {
    sum(!is.na(parts[[k]]$test))
  })
  scores <- c(reserve = sum(mu[row(mu) + col(mu) > nrow(mu) + 1]),
              loss_in = poisson_deviance(y, mu),
              loss_out = poisson_deviance(truth, mu),
              test_loss_per_cell = sum(test_loss) / sum(n_test))
  scores[!is.finite(scores)] <- NA
  data.frame(as.list(scores))
}

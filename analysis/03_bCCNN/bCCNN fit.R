source(here::here("analysis", "00_setup.R"))
library(keras3)

n <- cfg$data$n_dev
scale <- cfg$data$scale
phi_method <- cfg$ccodp$phi
train_cfg <- cfg$bccnn$training
ro_cfg <- cfg$data$rolling_origin

final_fit <- if (train_cfg$validation == "claim_level_split") "refit" else
  train_cfg$final_fit
variant <- paste(train_cfg$validation, final_fit, sep = "_")
tab_dir <- file.path(paths$tables, "03_bCCNN")
dir.create(tab_dir, recursive = TRUE, showWarnings = FALSE)

param <- list(hidden = cfg$bccnn$model$hidden,
              activation = cfg$bccnn$model$activation,
              dropout = cfg$bccnn$model$dropout,
              trainable = cfg$bccnn$model$trainable_embeddings,
              optimizer = train_cfg$optimizer,
              learning_rate = train_cfg$learning_rate,
              momentum = train_cfg$momentum,
              batch_size = train_cfg$batch_size,
              seed = cfg$seed)

sets <- readRDS(file.path(paths$interim, "triangles.rds"))
dat_upper <- sets$upper / scale
truth <- sets$test / scale

ccodp <- ccodp_fit(dat_upper, phi_method = phi_method)

tri <- incr2cum(as.triangle(sets$upper))
cl <- sum(predict(chainladder(tri))[, n] - getLatestCumulative(tri))
stopifnot(isTRUE(all.equal(sum(ccodp$reserve_o) * scale, cl,
                           tolerance = 1e-6)))

fit_file <- file.path(paths$processed, paste0("bccnn_fit_", variant, ".rds"))
fit_here <- claim_run(fit_file)
if (!fit_here && !file.exists(fit_file)) quit(save = "no")
if (fit_here) {
  t0 <- Sys.time()
  ro_fit <- NULL
  if (train_cfg$validation == "rolling_origin") {
    parts <- rolling_origin(dat_upper,
                            ro_cfg$test_periods,
                            ro_cfg$vali_periods,
                            ro_cfg$exclude)
    ro_fit <- rolling_origin_fit(parts,
                                 truth,
                                 param,
                                 train_cfg$max_epochs,
                                 final_fit)
    val <- ro_fit$final
    time_val <- ro_fit$time_fit
  } else {
    train <- sets$train / scale
    vali <- mask_zero_periods(sets$vali / scale, train)
    val <- bccnn_fit(ccodp_fit(train), train_cfg$max_epochs, param,
                     track = list(vali = vali))[c("history", "time")]
    h <- val$history
    val$best_epoch <- h$epoch[which.min(h$vali)]
    time_val <- val$time[["fit"]]
  }
  epochs <- if (is.null(train_cfg$epochs)) val$best_epoch else train_cfg$epochs
  t1 <- Sys.time()
  if (final_fit == "refit") {
    nn <- bccnn_fit(ccodp, epochs, param, track = list(truth = truth))
    mu_nn <- nn$mu
    h_fit <- nn$history
    nn_cells <- ccodp$cells
    time_final <- nn$time[["fit"]]
    save_model(nn$model,
               file.path(paths$models, paste0("bccnn_", variant, ".keras")),
               overwrite = TRUE)
  } else {
    mu_nn <- val$mu_path[[epochs + 1]]
    h_fit <- val$history
    nn_cells <- parts[[length(parts)]]$train
    time_final <- 0
  }
  t2 <- Sys.time()
  h <- val$history
  decrease_train <- 1 - h$train[h$epoch == epochs] / h$train[h$epoch == 0]
  decrease_vali <- 1 - h$vali[h$epoch == epochs] / h$vali[h$epoch == 0]
  w <- min(10, epochs)
  near <- h$epoch >= epochs + 1 - w & h$epoch <= epochs + 1 + w
  decrease_dropout <- if (epochs == 0) 0 else
    1 - mean(h$train_dropout[near]) / h$train_dropout[h$epoch == 1]
  phi_ccodp <- c(pearson = ccodp$phi_pearson, deviance = ccodp$phi_deviance)
  phi_bccnn <- phi_ccodp * (1 - max(0, decrease_vali))
  by_origin <- data.frame(origin = 1:n,
                          latest = rowSums(dat_upper, na.rm = TRUE),
                          true = rowSums(truth, na.rm = TRUE),
                          CL = ccodp$reserve_o,
                          bCCNN = rowSums(lower_triangle(mu_nn), na.rm = TRUE))
  by_origin$bias_CL <- by_origin$CL - by_origin$true
  by_origin$bias_bCCNN <- by_origin$bCCNN - by_origin$true
  save_run(list(variant = variant,
                param = param,
                best_epoch = val$best_epoch,
                epochs = epochs,
                cells = nn_cells,
                mu_ccodp = ccodp$mu,
                mu_bccnn = mu_nn,
                phi_ccodp = phi_ccodp,
                phi_bccnn = phi_bccnn,
                decrease = c(train = decrease_train,
                             dropout = decrease_dropout,
                             vali = decrease_vali),
                by_origin = by_origin,
                history_validation = val$history,
                history_fit = h_fit,
                rolling_origin = ro_fit$summary,
                epoch_time = ro_fit$epoch_time,
                time = c(early_stopping = as.numeric(t1 - t0, units = "secs"),
                         final_fit = as.numeric(t2 - t1, units = "secs"),
                         total = as.numeric(Sys.time() - t0, units = "secs")),
                time_fit = c(early_stopping = time_val,
                             final_fit = time_final,
                             total = time_val + time_final),
                info = run_info()),
           fit_file)
}
fit <- readRDS(fit_file)
epochs <- fit$epochs
mu_nn <- fit$mu_bccnn
phi_nn <- fit$phi_bccnn[[phi_method]]
by_origin <- fit$by_origin
round(rbind(clock = fit$time, keras = fit$time_fit), 1)

tot <- colSums(by_origin[, -1])

results <- c(
  "true reserves" = tot[["true"]],
  "CL reserves (ccODP)" = tot[["CL"]],
  "bCCNN reserves" = tot[["bCCNN"]],
  "bias CL" = tot[["CL"]] - tot[["true"]],
  "bias bCCNN" = tot[["bCCNN"]] - tot[["true"]],
  "bias CL (%)" = 100 * (tot[["CL"]] / tot[["true"]] - 1),
  "bias bCCNN (%)" = 100 * (tot[["bCCNN"]] / tot[["true"]] - 1),
  "in-sample loss ccODP" = ccodp$deviance,
  "in-sample loss bCCNN" = poisson_deviance(dat_upper, mu_nn),
  "out-of-sample loss ccODP" = poisson_deviance(truth, ccodp$mu),
  "out-of-sample loss bCCNN" = poisson_deviance(truth, mu_nn),
  "dispersion ccODP" = ccodp$phi,
  "dispersion bCCNN" = phi_nn,
  "gradient descent steps" = epochs,
  "payments after the last development period (not modelled)" =
    sum(sets$tail) / scale,
  "amounts in units of" = scale
)
results <- data.frame(quantity = names(results), value = unname(results))
if (final_fit != "refit") {
  results$quantity[results$quantity == "in-sample loss bCCNN"] <-
    "loss bCCNN on the observed triangle (validation cells out-of-sample)"
}
results

h <- fit$history_validation
validation <- c(
  "validation run length (epochs)" = max(h$epoch),
  "step with lowest validation loss" = fit$best_epoch,
  "steps used for the final fit" = epochs,
  "in-sample deviance without dropout at start (ccODP)" =
    h$train[h$epoch == 0],
  "in-sample deviance without dropout at the steps used" =
    h$train[h$epoch == epochs],
  "validation loss at start (ccODP)" = h$vali[h$epoch == 0],
  "validation loss at the steps used" = h$vali[h$epoch == epochs],
  "decrease in-sample deviance without dropout (%)" =
    100 * fit$decrease[["train"]],
  "decrease in-sample training loss with dropout (%, Figure 2)" =
    100 * fit$decrease[["dropout"]],
  "decrease out-of-sample validation loss (%)" = 100 * fit$decrease[["vali"]]
)
validation <- data.frame(quantity = names(validation),
                         value = unname(validation))
validation

ro <- fit$rolling_origin
if (!is.null(ro)) {
  ro$test_loss_per_cell_ccODP <- ro$test_loss_ccODP / ro$n_test
  ro$test_loss_per_cell_ccODP_train <- ro$test_loss_ccODP_train / ro$n_test
  ro$test_loss_per_cell_bCCNN <- ro$test_loss_bCCNN / ro$n_test
  tst <- ro[ro$partition != "final", ]
  test_error <- data.frame(partition = "test error (4.4)",
                           as.list(colSums(tst[, -1])))
  test_error[c("origin", "n_train", "n_vali", "best_epoch")] <- NA
  n_cells <- sum(tst$n_test)
  test_error$test_loss_per_cell_ccODP <- sum(tst$test_loss_ccODP) / n_cells
  test_error$test_loss_per_cell_ccODP_train <-
    sum(tst$test_loss_ccODP_train) / n_cells
  test_error$test_loss_per_cell_bCCNN <- sum(tst$test_loss_bCCNN) / n_cells
  ro <- rbind(ro, test_error)
  ro
}

steps_chosen_by <- if (epochs == fit$best_epoch) "lowest validation loss" else
  "override (config epochs)"
tables <- list(
  settings = data.frame(setting = c("early stopping on", "final network",
                                    "steps chosen by", "units"),
                        value = c(train_cfg$validation, final_fit,
                                  steps_chosen_by,
                                  format(scale, scientific = FALSE))),
  results = results,
  validation = validation,
  rolling_origin = ro,
  by_origin = rbind(by_origin, data.frame(origin = "total", as.list(tot))),
  ccodp_parameters = data.frame(period = 1:n, c = ccodp$intercept,
                                alpha = ccodp$alpha, beta = ccodp$beta),
  mu_ccODP = data.frame(origin = 1:n, ccodp$mu, check.names = FALSE),
  mu_bCCNN = data.frame(origin = 1:n, mu_nn, check.names = FALSE),
  history_validation = fit$history_validation,
  history_fit = fit$history_fit,
  time = data.frame(fit = names(fit$time),
                    seconds = unname(fit$time),
                    seconds_keras = unname(fit$time_fit))
)
for (k in names(tables)) {
  if (!is.null(tables[[k]])) {
    fwrite(tables[[k]],
           file.path(tab_dir, paste0("bccnn_", variant, "_", k, ".csv")))
  }
}

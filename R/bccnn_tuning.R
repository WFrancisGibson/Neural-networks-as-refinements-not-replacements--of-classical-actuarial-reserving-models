bccnn_tunable <- c("hidden",
                   "activation",
                   "dropout",
                   "trainable",
                   "optimizer",
                   "learning_rate",
                   "momentum",
                   "batch_size")


bccnn_tscv_score <- function(parts,
                             hp,
                             param,
                             seeds,
                             max_epochs,
                             final_fit = "refit",
                             fit = rolling_origin_fit) {
  hp_check(hp, bccnn_tunable)
  tests <- Filter(function(p) !p$final, parts)
  base_col <- if (final_fit == "refit") "test_loss_ccODP" else
    "test_loss_ccODP_train"
  runs <- NULL
  times <- NULL
  for (s in seeds) {
    p <- modifyList(param, hp)
    p$seed <- s
    ro_fit <- fit(tests, NULL, p, max_epochs, final_fit)
    ro <- ro_fit$summary
    runs <- rbind(runs,
                  data.frame(seed = s,
                             origin = ro$origin,
                             n_test = ro$n_test,
                             steps = ro$best_epoch,
                             loss = ro$test_loss_bCCNN,
                             loss_baseline = ro[[base_col]],
                             test_actual = ro$test_actual,
                             test_bCCNN = ro$test_bCCNN,
                             test_ccODP = ro$test_ccODP,
                             time_early_stop = ro$time_early_stop,
                             time_refit = ro$time_refit))
    times <- rbind(times, data.frame(seed = s, epoch_ms(ro_fit$epoch_time)))
  }
  c(tscv_summary(runs, hp), list(epoch_time = times))
}

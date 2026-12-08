source(here::here("analysis", "00_setup.R"))

n <- cfg$data$n_dev
scale <- cfg$data$scale
phi_method <- cfg$ccodp$phi
train_cfg <- cfg$bccnn$training
final_fit <- if (train_cfg$validation == "claim_level_split") "refit" else
  train_cfg$final_fit
variant <- paste(train_cfg$validation, final_fit, sep = "_")
tab_dir <- file.path(paths$tables, "03_bCCNN")
dir.create(tab_dir, recursive = TRUE, showWarnings = FALSE)
nsim <- cfg$ccodp$nsim
nsim_nn <- cfg$bccnn$bootstrap$nsim
n_chunks <- cfg$bccnn$bootstrap$chunks

sets <- readRDS(file.path(paths$interim, "triangles.rds"))
ccodp <- ccodp_fit(sets$upper / scale, phi_method = phi_method)
fit <- readRDS(file.path(paths$processed,
                         paste0("bccnn_fit_", variant, ".rds")))
by_origin <- fit$by_origin
tot <- colSums(by_origin[, -1])
phi_ccodp <- fit$phi_ccodp
phi_bccnn <- fit$phi_bccnn
phi_nn <- phi_bccnn[[phi_method]]

label <- c(pearson = "Pearson dispersion", deviance = "deviance dispersion")

rmsep <- NULL
boot_totals <- NULL
for (k in names(phi_ccodp)) {
  set.seed(cfg$seed)
  boot <- ccodp_bootstrap(ccodp, phi_ccodp[[k]], nsim)
  method <- paste0("ccODP, ", label[[k]])
  rmsep <- rbind(rmsep,
                 rmsep_table(method, phi_ccodp[[k]], ccodp$reserve_o, boot))
  boot_totals <- rbind(boot_totals,
                       data.frame(method = method, total = rowSums(boot)))
}

if (nsim_nn > 0) {
  key <- list(mu = fit$mu_bccnn,
              phi = phi_nn,
              epochs = fit$epochs,
              param = fit$param,
              nsim = nsim_nn,
              chunks = n_chunks)
  boot_nn <- lapply(seq_len(n_chunks), function(k) {
    readRDS(file.path(paths$processed,
                      paste0("bccnn_bootstrap_", variant, "_c", k, ".rds")))
  })
  stopifnot("chunks of another network or other settings" =
              sapply(boot_nn, function(x) identical(x$key, key)))
  reserves_nn <- do.call(rbind, lapply(boot_nn, `[[`, "reserves"))
  stopifnot(nrow(reserves_nn) == nsim_nn, all(is.finite(reserves_nn)))
  method <- paste0("bCCNN, ", label[[phi_method]])
  rmsep <- rbind(rmsep,
                 rmsep_table(method, phi_nn, by_origin$bCCNN, reserves_nn))
  boot_totals <- rbind(boot_totals,
                       data.frame(method = method,
                                  total = rowSums(reserves_nn)))
  time_nn <- unlist(lapply(boot_nn, `[[`, "time"))
  time_fit_nn <- unlist(lapply(boot_nn, `[[`, "time_fit"))
  print(round(c("refits" = nsim_nn,
                "seconds per refit (median)" = median(time_nn),
                "hours of all refits" = sum(time_nn) / 3600,
                "seconds per Keras fit (median)" = median(time_fit_nn),
                "hours of all Keras fits" = sum(time_fit_nn) / 3600), 2))
}
rownames(rmsep) <- NULL

rmsep_total <- rmsep[rmsep$origin == "total", -2]
rmsep_total$cv <- rmsep_total$rmsep / rmsep_total$reserve
rmsep_total$true <- tot[["true"]]
rmsep_total$bias <- rmsep_total$reserve - rmsep_total$true
rownames(rmsep_total) <- NULL
cbind(rmsep_total[1], round(rmsep_total[-1], 3))

dispersion <- data.frame(model = rep(c("ccODP", "bCCNN"), each = 2),
                         phi_estimate = names(c(phi_ccodp, phi_bccnn)),
                         phi = unname(c(phi_ccodp, phi_bccnn)),
                         reserve = rep(c(tot[["CL"]], tot[["bCCNN"]]),
                                       each = 2))
dispersion$process_sd <- sqrt(dispersion$phi * dispersion$reserve)
disp_method <- paste0(dispersion$model, ", ", label[dispersion$phi_estimate])
dispersion$rmsep <- rmsep_total$rmsep[match(disp_method, rmsep_total$method)]
dispersion

tables <- list(rmsep_total = rmsep_total,
               rmsep_by_origin = rmsep,
               dispersion = dispersion,
               bootstrap_totals = boot_totals)
for (k in names(tables)) {
  fwrite(tables[[k]],
         file.path(tab_dir, paste0("bccnn_", variant, "_", k, ".csv")))
}

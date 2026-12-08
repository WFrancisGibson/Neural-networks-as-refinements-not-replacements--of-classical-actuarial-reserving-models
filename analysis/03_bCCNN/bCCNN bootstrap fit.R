source(here::here("analysis", "00_setup.R"))
library(keras3)

train_cfg <- cfg$bccnn$training
final_fit <- if (train_cfg$validation == "claim_level_split") "refit" else
  train_cfg$final_fit
variant <- paste(train_cfg$validation, final_fit, sep = "_")
nsim <- cfg$bccnn$bootstrap$nsim
n_chunks <- cfg$bccnn$bootstrap$chunks

fit <- readRDS(file.path(paths$processed,
                         paste0("bccnn_fit_", variant, ".rds")))
phi_nn <- fit$phi_bccnn[[cfg$ccodp$phi]]

set.seed(cfg$seed)
y_boot <- replicate(nsim,
                    ccodp_sample(fit$mu_bccnn, phi_nn, fit$cells),
                    simplify = FALSE)

key <- list(mu = fit$mu_bccnn,
            phi = phi_nn,
            epochs = fit$epochs,
            param = fit$param,
            nsim = nsim,
            chunks = n_chunks)
chunks <- split(seq_len(nsim), ceiling(n_chunks * seq_len(nsim) / nsim))
chunk_files <- file.path(paths$processed,
                         paste0("bccnn_bootstrap_", variant, "_c",
                                seq_along(chunks), ".rds"))

stale <- Filter(function(f) !identical(readRDS(f)$key, key),
                chunk_files[file.exists(chunk_files)])
basename(stale)
stopifnot("saved chunks of another network" = length(stale) == 0)

for (k in seq_along(chunks)) {
  if (!claim_run(chunk_files[k])) next
  boot <- bccnn_bootstrap(y_boot,
                          chunks[[k]],
                          fit$cells,
                          fit$epochs,
                          fit$param)
  save_run(list(key = key,
                refits = chunks[[k]],
                reserves = boot$reserves,
                time = boot$time,
                time_fit = boot$time_fit,
                info = run_info()),
           chunk_files[k])
  cat(format(Sys.time(), "%H:%M"), "bCCNN bootstrap", variant, "chunk", k,
      "of", length(chunks), "\n")
}

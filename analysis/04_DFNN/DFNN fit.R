source(here::here("analysis", "00_setup.R"))
library(keras3)

n_ay <- cfg$data$n_dev
units <- cfg$data$scale
age <- cfg$dfnn$coding$age
tag <- cfg$dfnn$coding$tag

runs <- dfnn_runs(cfg$dfnn, cfg$seed)
parts <- sapply(runs, `[[`, "part")
part <- commandArgs(trailingOnly = TRUE)
stopifnot(part %in% parts)
if (length(part) > 0) runs <- runs[parts %in% part]
length(runs)

cells <- readRDS(file.path(paths$interim, "dfnn_cells.rds"))
cum <- as.matrix(cells[, paste0("cum_", 0:(n_ay - 1)), with = FALSE])
inputs <- readRDS(file.path(paths$interim, paste0(tag, "_inputs.rds")))
x_id <- inputs$x_id
x <- inputs$x[x_id, ]
learn_rows <- inputs$learn_rows
homogeneous <- readRDS(file.path(paths$processed, "dfnn_homogeneous.rds"))

model_dir <- file.path(paths$models, tag)
dir.create(model_dir, showWarnings = FALSE)
balance_file <- file.path(paths$processed,
                          paste0(tag, "_fit_variant_4_adam_balance_correction",
                                 ".rds"))
for (run_name in names(runs)) {
  run_file <- file.path(paths$processed,
                        paste0(tag, "_fit_", run_name, ".rds"))
  if (!claim_run(run_file)) next
  clear_session()
  run <- runs[[run_name]]
  model_prefix <- NULL
  if (run$param$seed == cfg$seed) model_prefix <- file.path(model_dir, run_name)
  fits <- dfnn_run_fit(cum,
                       x,
                       learn_rows,
                       inputs$x,
                       run,
                       units,
                       model_prefix)
  cat(sprintf("%s: %.0f s, epochs used %s, loss %.1f (homogeneous %.1f)\n",
              run_name,
              sum(sapply(fits, `[[`, "run_time")),
              paste(sapply(fits, `[[`, "epochs_used"), collapse = " "),
              sum(sapply(fits, `[[`, "loss")) / units,
              sum(homogeneous$loss) / units))
  result <- list(run = run_name,
                 age = age,
                 q = run$q,
                 param = run$param,
                 cl_initialisation = run$cl_initialisation,
                 f_x = sapply(fits, `[[`, "f_new"),
                 fits = lapply(fits, function(fit) {
                   fit[setdiff(names(fit), c("f_learn", "f_new"))]
                 }),
                 info = run_info())
  if (run_name == "variant_4_adam") {
    save_run(dfnn_balance(result, cum, x_id, learn_rows), balance_file)
  }
  save_run(result, run_file)
}

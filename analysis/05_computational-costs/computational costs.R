source(here::here("analysis", "00_setup.R"))
tab_dir <- file.path(paths$tables, "05_computational-costs")
dir.create(tab_dir, recursive = TRUE, showWarnings = FALSE)

tags <- sapply(c("default", "numeric_coding"), function(p) {
  config::get("dfnn", config = p, file = here::here("config.yml"))$coding$tag
})
prefix <- sapply(dfnn_initialisations(cfg$dfnn), `[[`, "prefix")

run_files <- function(pattern, dir = paths$processed) {
  list.files(dir, pattern = pattern, full.names = TRUE)
}

fits_of <- function(fit,
                    epochs,
                    seconds_fit,
                    seconds_build = NA_real_,
                    seconds_total = NA_real_,
                    networks = 1) {
  data.table(fit, networks, epochs, seconds_fit, seconds_build, seconds_total)
}
epochs_of <- function(fit, epoch, seconds, seconds_predict = NA_real_) {
  data.table(fit,
             epoch,
             seconds = round(seconds, 4),
             seconds_predict = round(seconds_predict, 4))
}

epoch_sums <- function(e) {
  e[,
    .(epochs = max(epoch),
      seconds_fit = sum(seconds, seconds_predict, na.rm = TRUE)),
    by = fit]
}

run_rows <- function(fits, model, task, run, run_seconds, info) {
  data.table(model = model,
             task = task,
             run = run,
             fits,
             seconds_per_epoch = ifelse(fits$epochs > 0,
                                        fits$seconds_fit / fits$epochs,
                                        NA),
             run_seconds = run_seconds,
             host = info$host,
             cores = info$cores,
             workers = info$workers,
             threads = info$threads,
             time = info$time)
}

runs_tab <- list()
epochs_tab <- list()
blocks_tab <- list()

for (f in run_files("^bccnn_fit_[a-z_]+[.]rds$")) {
  x <- readRDS(f)
  task <- paste0("bccnn.fit.", x$variant)
  h <- x$history_validation
  ro <- x$rolling_origin
  if (is.null(ro)) {
    fits <- fits_of("halves early_stop",
                    max(h$epoch),
                    x$time_fit[["early_stopping"]])
    epochs <- epochs_of("halves early_stop", h$epoch, h$time, h$time_predict)
  } else {
    refit <- ro[!is.na(ro$time_refit), ]
    fits <- rbind(fits_of(paste(ro$partition, "early_stop"),
                          max(h$epoch),
                          ro$time_early_stop,
                          ro$time_build),
                  fits_of(paste(refit$partition, "refit", recycle0 = TRUE),
                          refit$best_epoch,
                          refit$time_refit))
    et <- x$epoch_time
    epochs <- epochs_of(paste(et$partition, et$fit),
                        et$epoch,
                        et$time,
                        et$time_predict)
  }
  if (endsWith(x$variant, "_refit")) {
    h <- x$history_fit
    fits <- rbind(fits,
                  fits_of("final refit", x$epochs, x$time_fit[["final_fit"]]))
    epochs <- rbind(epochs,
                    epochs_of("final refit", h$epoch, h$time, h$time_predict))
  }
  runs_tab[[f]] <- run_rows(fits, "bccnn", task, x$variant,
                            x$time[["total"]], x$info)
  epochs_tab[[f]] <- data.table(model = "bccnn", task = task,
                                run = x$variant, epochs)
}

for (f in run_files("^bccnn_bootstrap_[a-z_]+_c[0-9]+[.]rds$")) {
  x <- readRDS(f)
  name <- sub("^bccnn_bootstrap_(.*)_(c[0-9]+)[.]rds$", "\\1 \\2", basename(f))
  name <- strsplit(name, " ")[[1]]
  fits <- fits_of(paste("refit", x$refits),
                  x$key$epochs,
                  x$time_fit,
                  seconds_total = x$time)
  runs_tab[[f]] <- run_rows(fits, "bccnn", paste0("bccnn.bootstrap.", name[1]),
                            name[2], sum(x$time), x$info)
}

for (f in run_files("[.]rds$", file.path(paths$processed, "bccnn_tuning"))) {
  x <- readRDS(f)
  et <- x$epoch_time
  r <- x$runs
  r$partition <- ave(r$seed, r$seed, FUN = seq_along)
  refit <- r[!is.na(r$time_refit), ]
  fits <- rbind(fits_of(paste("seed", r$seed, r$partition, "early_stop"),
                        max(et$epoch),
                        r$time_early_stop),
                fits_of(paste("seed", refit$seed, refit$partition, "refit",
                              recycle0 = TRUE),
                        refit$steps,
                        refit$time_refit))
  runs_tab[[f]] <- run_rows(fits, "bccnn", "bccnn.search", x$label,
                            x$run_time, x$info)
  epochs_tab[[f]] <- data.table(model = "bccnn",
                                task = "bccnn.search",
                                run = x$label,
                                epochs_of(paste("seed", et$seed,
                                                et$partition, et$fit),
                                          et$epoch,
                                          et$time / 1000,
                                          et$time_predict / 1000))
}
for (f in run_files("^bccnn_tuning_search[.]rds$")) {
  x <- readRDS(f)
  for (m in names(x$final_epoch_time)) {
    et <- x$final_epoch_time[[m]]
    run <- paste("final", m)
    epochs <- epochs_of(paste(et$partition, et$fit),
                        et$epoch,
                        et$time / 1000,
                        et$time_predict / 1000)
    sums <- epoch_sums(epochs)
    runs_tab[[paste(f, m)]] <- run_rows(
      fits_of(sums$fit, sums$epochs, sums$seconds_fit),
      "bccnn", "bccnn.search", run,
      x$final$seconds[x$final$model == m], x$info
    )
    epochs_tab[[paste(f, m)]] <- data.table(model = "bccnn",
                                            task = "bccnn.search",
                                            run = run,
                                            epochs)
  }
}

grid_fit <- function(partition, fit, steps) {
  ifelse(fit == "refit", paste(partition, fit, steps), paste(partition, fit))
}
for (f in run_files("^bccnn_grid_fit_.*[.]rds$")) {
  x <- readRDS(f)
  ro <- x$rolling_origin
  blocks <- x$epoch_blocks
  early <- unique(ro[c("partition", "time_build", "time_early_stop")])
  refit <- unique(ro[!is.na(ro$time_refit),
                     c("partition", "steps", "time_refit")])
  fits <- rbind(fits_of(paste(early$partition, "early_stop"),
                        max(blocks$steps[blocks$fit == "early_stop"]),
                        early$time_early_stop,
                        early$time_build),
                fits_of(paste(refit$partition, "refit", refit$steps,
                              recycle0 = TRUE),
                        refit$steps,
                        refit$time_refit))
  runs_tab[[f]] <- run_rows(fits, "bccnn", "bccnn.grid", x$run, x$run_time,
                            x$info)
  blocks_tab[[f]] <- data.table(
    model = "bccnn",
    task = "bccnn.grid",
    run = x$run,
    fit = grid_fit(blocks$partition, blocks$fit, blocks$steps),
    block = blocks$block,
    milliseconds = blocks$time,
    milliseconds_predict = blocks$time_predict
  )
  et <- x$epoch_time
  if (!is.null(et)) {
    epochs_tab[[f]] <- data.table(model = "bccnn",
                                  task = "bccnn.grid",
                                  run = x$run,
                                  epochs_of(grid_fit(et$partition, et$fit,
                                                     et$steps),
                                            et$epoch,
                                            et$time / 1000,
                                            et$time_predict / 1000))
  }
}

for (tag in tags) {
  for (f in run_files(paste0("^", tag, "_fit_.*[.]rds$"))) {
    run <- sub(paste0("^", tag, "_fit_(.*)[.]rds$"), "\\1", basename(f))
    if (run == "variant_4_adam_balance_correction") next
    part <- "main"
    for (g in names(prefix)) if (startsWith(run, prefix[[g]])) part <- g
    task <- paste0(tag, ".", part)
    x <- readRDS(f)
    nets <- x$fits
    j <- paste0("j", seq_along(nets))
    seconds_fit <- sapply(nets, `[[`, "run_time")
    seconds_build <- sapply(nets, `[[`, "time_build")
    seconds_total <- seconds_fit + seconds_build +
      sapply(nets, `[[`, "time_predict")
    fits <- fits_of(j,
                    sapply(nets, `[[`, "epochs_run"),
                    seconds_fit,
                    seconds_build,
                    seconds_total)
    runs_tab[[f]] <- run_rows(fits, "dfnn", task, run, sum(seconds_total),
                              x$info)
    if (part == "main" || x$param$seed == cfg$seed) {
      h <- lapply(nets, `[[`, "history")
      epochs_tab[[f]] <- data.table(
        model = "dfnn",
        task = task,
        run = run,
        epochs_of(rep(j, sapply(h, nrow)),
                  unlist(lapply(h, `[[`, "epoch")),
                  unlist(lapply(h, `[[`, "time")))
      )
    }
  }
}

runs_tab <- rbindlist(c(
  list(run_rows(fits_of(character(), numeric(), numeric()),
                character(), character(), character(), numeric(),
                list(host = character(), cores = numeric(),
                     workers = numeric(), threads = character(),
                     time = character()))),
  runs_tab
))
epochs_tab <- rbindlist(c(
  list(data.table(model = character(), task = character(),
                  run = character(),
                  epochs_of(character(), numeric(), numeric()))),
  epochs_tab
))
blocks_tab <- rbindlist(c(
  list(data.table(model = character(), task = character(),
                  run = character(), fit = character(), block = numeric(),
                  milliseconds = numeric(),
                  milliseconds_predict = numeric())),
  blocks_tab
))

by_task <- runs_tab[,
                    .(runs = uniqueN(run),
                      fits = .N,
                      networks = sum(networks),
                      hours_fit = sum(seconds_fit) / 3600,
                      hours_run = sum(run_seconds[!duplicated(run)]) / 3600,
                      seconds_per_epoch = sum(seconds_fit[!is.na(epochs)]) /
                        sum(epochs, na.rm = TRUE)),
                    by = .(model, task)]
cbind(by_task[, 1:5], round(by_task[, 6:8], 4))
c("rows of timings_epochs" = nrow(epochs_tab),
  "rows of timings_epoch_blocks" = nrow(blocks_tab))

fwrite(runs_tab, file.path(tab_dir, "timings_runs.csv"))
fwrite(epochs_tab, file.path(tab_dir, "timings_epochs.csv.gz"))
fwrite(blocks_tab, file.path(tab_dir, "timings_epoch_blocks.csv.gz"))

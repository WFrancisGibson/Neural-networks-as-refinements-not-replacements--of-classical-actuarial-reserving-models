claim_run <- function(run_file) {
  if (file.exists(run_file)) return(FALSE)
  slot <- Sys.getenv("RUN_SLOT")
  if (slot == "") return(TRUE)
  taken <- getOption("runs_taken", 0)
  if (taken >= as.numeric(Sys.getenv("RUN_MAX", "Inf"))) return(FALSE)
  lock <- paste0(run_file, ".lock")
  if (!dir.create(lock, showWarnings = FALSE)) return(FALSE)
  if (file.exists(run_file)) {
    unlink(lock, recursive = TRUE)
    return(FALSE)
  }
  file.create(file.path(lock, paste0("slot_", slot)))
  options(runs_taken = taken + 1)
  TRUE
}

save_run <- function(x, run_file) {
  tmp <- paste0(run_file, ".tmp")
  saveRDS(x, tmp, compress = "xz")
  file.rename(tmp, run_file)
  unlink(paste0(run_file, ".lock"), recursive = TRUE)
}

run_info <- function() {
  list(host = Sys.info()[["nodename"]],
       cores = parallel::detectCores(),
       workers = as.numeric(Sys.getenv("RUN_WORKERS", "1")),
       threads = Sys.getenv("TF_NUM_INTRAOP_THREADS", "all"),
       slot = Sys.getenv("RUN_SLOT"),
       time = format(Sys.time(), "%Y-%m-%d %H:%M:%S"))
}

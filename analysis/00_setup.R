suppressPackageStartupMessages({
  library(data.table)
  library(ChainLadder)
  library(ggplot2)
})

cfg <- config::get(file = here::here("config.yml"))
cfg$data <- cfg$datasets[[cfg$dataset]]

paths <- lapply(cfg$paths, function(p) {
  here::here(cfg$run_root, p, cfg$dataset)
})
paths$raw <- here::here(cfg$paths$raw)
for (p in paths) dir.create(p, showWarnings = FALSE, recursive = TRUE)
set.seed(cfg$seed)

py_req <- trimws(sub("#.*", "", readLines(here::here("requirements.txt"))))
py_req <- py_req[py_req != ""]
reticulate::py_require(python_version = "3.12")
setHook(packageEvent("keras3", "onLoad"),
        function(...) reticulate::py_require(py_req))

for (f in list.files(here::here("R"), pattern = "\\.R$", full.names = TRUE)) {
  source(f)
}

writeLines(capture.output(sessionInfo()),
           file.path(paths$logs, "sessionInfo.txt"))

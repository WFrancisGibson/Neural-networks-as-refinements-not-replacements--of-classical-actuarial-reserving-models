source(here::here("analysis", "00_setup.R"))
tab_dir <- file.path(paths$tables, "01_distribution-free-chain-ladder")
dir.create(tab_dir, recursive = TRUE, showWarnings = FALSE)

n <- cfg$data$n_dev
sets <- readRDS(file.path(paths$interim, "triangles.rds"))
tri <- incr2cum(as.triangle(sets$upper))

dfcl <- MackChainLadder(tri, est.sigma = "Mack")
dfcl

latest <- as.numeric(getLatestCumulative(tri))
res <- reserves_table(latest,
                      ibnr = as.numeric(dfcl$FullTriangle[, n]) - latest,
                      se = as.numeric(dfcl$Mack.S.E[, n]),
                      true = rowSums(sets$test, na.rm = TRUE))
total <- reserves_total(res,
                        ibnr = sum(res$ibnr),
                        se = unname(dfcl$Total.Mack.S.E),
                        tail = sum(sets$tail))
round(total)
save_reserves(res, total, "dfcl", tab_dir)

fwrite(data.frame(origin = 1:n, unclass(tri), check.names = FALSE),
       file.path(paths$interim, "cumulative_triangle.csv"))

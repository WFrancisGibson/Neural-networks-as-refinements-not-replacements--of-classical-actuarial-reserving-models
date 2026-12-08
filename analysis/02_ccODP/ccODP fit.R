source(here::here("analysis", "00_setup.R"))
tab_dir <- file.path(paths$tables, "02_ccODP")
dir.create(tab_dir, recursive = TRUE, showWarnings = FALSE)

n <- cfg$data$n_dev
sets <- readRDS(file.path(paths$interim, "triangles.rds"))
tri <- incr2cum(as.triangle(sets$upper))
latest <- as.numeric(getLatestCumulative(tri))

glm_fit <- glmReserve(tri)

round(c(ccODP = glm_fit$summary["total", "IBNR"],
        CL = sum(predict(chainladder(tri))[, n] - latest)))

s <- glm_fit$summary[as.character(1:n), ]
res <- reserves_table(latest,
                      ibnr = ifelse(is.na(s$IBNR), 0, s$IBNR),
                      se = 0,
                      true = rowSums(sets$test, na.rm = TRUE))
total <- reserves_total(res,
                        ibnr = glm_fit$summary["total", "IBNR"],
                        se = 0,
                        tail = sum(sets$tail))
res <- res[setdiff(names(res), c("se", "cv"))]
total <- total[setdiff(names(total), c("se", "cv"))]
save_reserves(res, total, "ccodp", tab_dir)
round(total)

scale <- cfg$data$scale
ccodp <- ccodp_fit(sets$upper / scale)
phi <- c(pearson = ccodp$phi_pearson, deviance = ccodp$phi_deviance)

phi_glm <- with(glm_fit$model,
                sum(weights * residuals^2) / df.residual) / scale
stopifnot(isTRUE(all.equal(phi[["pearson"]], phi_glm, tolerance = 1e-5)))

cells <- ccodp$cells
mu <- ccodp$mu[cells]
r <- (ccodp$y[cells] - mu) / sqrt(mu)
dispersion <- c(
  "observed cells |D_I|" = sum(cells),
  "parameters I + J" = sum(cells) - ccodp$df,
  "degrees of freedom |D_I| - (I + J)" = ccodp$df,
  "Pearson statistic" = sum(r^2),
  "Poisson deviance (unscaled)" = ccodp$deviance,
  "Pearson dispersion" = phi[["pearson"]],
  "deviance dispersion" = phi[["deviance"]],
  "deviance dispersion / Pearson dispersion" =
    phi[["deviance"]] / phi[["pearson"]],
  "amounts in units of" = scale
)
dispersion <- data.frame(quantity = names(dispersion),
                         value = unname(dispersion))
cbind(dispersion[1],
      value = format(dispersion$value,
                     digits = 4,
                     scientific = FALSE,
                     drop0trailing = TRUE))

reserve <- ccodp$reserve_o
true_o <- rowSums(sets$test, na.rm = TRUE) / scale
nsim <- cfg$ccodp$nsim

label <- c(pearson = "Pearson dispersion", deviance = "deviance dispersion")
rmsep <- NULL
boot <- list()
for (k in names(phi)) {
  set.seed(cfg$seed)
  boot[[k]] <- ccodp_bootstrap(ccodp, phi[[k]], nsim)
  rmsep <- rbind(rmsep,
                 rmsep_table(label[[k]],
                             phi[[k]],
                             reserve,
                             boot[[k]]))
}
rownames(rmsep) <- NULL

rmsep_total <- rmsep[rmsep$origin == "total", -2]
rmsep_total$cv <- rmsep_total$rmsep / rmsep_total$reserve
rmsep_total$true <- sum(true_o)
rmsep_total$bias <- rmsep_total$reserve - rmsep_total$true
rownames(rmsep_total) <- NULL
cbind(rmsep_total[1], round(rmsep_total[-1], 3))

methods <- unique(rmsep$method)
round(matrix(rmsep$rmsep,
             ncol = length(methods),
             dimnames = list(origin = c(2:n, "total"), method = methods)),
      2)

boot_totals <- data.frame(
  method = rep(unname(label[names(boot)]), each = nsim),
  total = c(rowSums(boot$pearson),
            rowSums(boot$deviance))
)

tables <- list(dispersion = dispersion,
               rmsep_by_origin = rmsep,
               rmsep_total = rmsep_total,
               bootstrap_totals = boot_totals)
for (k in names(tables)) {
  fwrite(tables[[k]], file.path(tab_dir, paste0("ccodp_", k, ".csv")))
}

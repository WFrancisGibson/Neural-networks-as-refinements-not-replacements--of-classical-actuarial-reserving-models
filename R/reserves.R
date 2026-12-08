reserves_table <- function(latest, ibnr, se, true) {
  ultimate <- latest + ibnr
  data.frame(origin = seq_along(latest),
             latest = latest,
             dev_to_date = latest / ultimate,
             ultimate = ultimate,
             ibnr = ibnr,
             se = se,
             cv = ifelse(ibnr > 0, se / ibnr, NA),
             true = true,
             bias = ibnr - true)
}

reserves_total <- function(res, ibnr, se, tail) {
  latest <- sum(res$latest)
  true <- sum(res$true)
  c(latest = latest,
    ultimate = latest + ibnr,
    ibnr = ibnr,
    se = se,
    cv = se / ibnr,
    true = true,
    bias = ibnr - true,
    tail = tail)
}

save_reserves <- function(res, total, name, dir = paths$tables) {
  fwrite(res, file.path(dir, paste0(name, "_by_origin.csv")))
  fwrite(as.list(total), file.path(dir, paste0(name, "_total.csv")))
}

rmsep_table <- function(method, phi, reserve, boot) {
  keep <- reserve > 0
  boot <- unname(cbind(boot[, keep], rowSums(boot)))
  reserve <- unname(c(reserve[keep], sum(reserve)))
  est_var <- apply(boot, 2, var)
  dev <- sweep(boot, 2, colMeans(boot))
  var_se <- sqrt((colMeans(dev^4) - colMeans(dev^2)^2) / nrow(boot))
  rmsep <- sqrt(phi * reserve + est_var)
  data.frame(method = method,
             origin = c(which(unname(keep)), "total"),
             phi = phi,
             reserve = reserve,
             boot_mean = colMeans(boot),
             process_sd = sqrt(phi * reserve),
             estimation_sd = sqrt(est_var),
             rmsep = rmsep,
             mc_se = var_se / (2 * rmsep))
}

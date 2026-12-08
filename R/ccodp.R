ccodp_fit <- function(y, cells = !is.na(y), phi_method = "deviance") {
  n <- nrow(y)
  dat <- data.frame(Y  = y[cells],
                    AY = factor(row(y)[cells], levels = 1:n),
                    DY = factor(col(y)[cells], levels = 1:n))
  d_glm <- glm(Y ~ AY + DY, data = dat, family = quasipoisson(),
               control = glm.control(epsilon = 1e-12, maxit = 100))
  b <- coef(d_glm)
  intercept <- b[["(Intercept)"]]
  alpha <- c(0, unname(b[paste0("AY", 2:n)]))
  beta <- c(0, unname(b[paste0("DY", 2:n)]))
  mu <- exp(intercept + outer(alpha, beta, "+"))
  dimnames(mu) <- list(origin = 1:n, dev = 1:n)
  y_fit <- ifelse(cells, y, NA)
  deviance <- poisson_deviance(y_fit, mu)
  df <- sum(cells) - (2 * n - 1)
  phi_deviance <- deviance / df
  phi_pearson <- sum((y_fit - mu)^2 / mu, na.rm = TRUE) / df
  list(intercept = intercept,
       alpha = alpha,
       beta = beta,
       mu = mu,
       y = y,
       cells = cells,
       deviance = deviance,
       df = df,
       phi_deviance = phi_deviance,
       phi_pearson = phi_pearson,
       phi = if (phi_method == "deviance") phi_deviance else phi_pearson,
       reserve_o = rowSums(lower_triangle(mu), na.rm = TRUE))
}

ccodp_sample <- function(mu, phi, cells) {
  y <- matrix(NA, nrow(mu), ncol(mu))
  y[cells] <- phi * rpois(sum(cells), mu[cells] / phi)
  y
}

ccodp_bootstrap <- function(ccodp, phi, nsim) {
  t(replicate(nsim, {
    y <- ccodp_sample(ccodp$mu, phi, ccodp$cells)
    ccodp_fit(y, ccodp$cells)$reserve_o
  }))
}

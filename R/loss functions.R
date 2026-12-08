poisson_deviance <- function(y, mu) {
  keep <- which(!is.na(y))
  y <- y[keep]
  mu <- mu[keep]
  2 * sum(mu - y + ifelse(y > 0, y * log(y / mu), 0))
}

keras_to_deviance <- function(loss, y) {
  2 * length(y) * loss + 2 * sum(ifelse(y > 0, y * log(y), 0) - y)
}

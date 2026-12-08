claims_triangle <- function(trans, n, tail = FALSE) {
  ay <- trans$occurrence_period
  dy <- trans$payment_period - trans$occurrence_period + 1
  if (tail) dy <- pmin(dy, n)
  keep <- which(dy <= n)
  cell <- (dy[keep] - 1) * n + ay[keep]
  paid <- rowsum(trans$payment_inflated[keep], cell)
  tri <- matrix(0, n, n, dimnames = list(origin = 1:n, dev = 1:n))
  tri[as.integer(rownames(paid))] <- paid[, 1]
  tri
}

upper_triangle <- function(tri) {
  tri[row(tri) + col(tri) > nrow(tri) + 1] <- NA
  tri
}
lower_triangle <- function(tri) {
  tri[row(tri) + col(tri) <= nrow(tri) + 1] <- NA
  tri
}

triangle_sets <- function(trans, n) {
  full <- claims_triangle(trans, n)
  late <- which(trans$payment_period - trans$occurrence_period + 1 > n)
  late_paid <- rowsum(trans$payment_inflated[late],
                      trans$occurrence_period[late])
  tail <- rep(0, n)
  tail[as.integer(rownames(late_paid))] <- late_paid[, 1]
  claims <- unique(trans[, c("claim_no", "occurrence_period")])
  claims <- claims[order(claims$occurrence_period, claims$claim_no), ]
  claims$vali <- rep(c(1, 2), length.out = nrow(claims))
  half <- claims$vali[match(trans$claim_no,
                            claims$claim_no)]
  list(full  = full,
       upper = upper_triangle(full),
       test  = lower_triangle(full),
       train = upper_triangle(claims_triangle(trans[which(half == 1), ], n)),
       vali  = upper_triangle(claims_triangle(trans[which(half == 2), ], n)),
       tail  = tail)
}

rolling_origin <- function(y, test_periods, vali_periods, exclude) {
  n <- nrow(y)
  lapply(c(n - sort(test_periods, decreasing = TRUE), n), function(c0) {
    y0 <- unname(y[1:c0, 1:c0])
    cal <- row(y0) + col(y0) - 1
    vali <- cal <= c0 & cal > c0 - vali_periods &
      row(y0) > exclude & col(y0) > exclude
    if (exclude >= 2) {
      k <- vali_periods * (exclude - 1)
      lo <- exclude + 1
      hi <- c0 - vali_periods - exclude + 1
      ay <- round(lo + (hi - lo) * (1:k - 0.5) / k)
      dy <- rep(exclude:2, length.out = k)
      vali[cbind(ay, dy)] <- TRUE
    }
    list(origin = c0,
         n = n,
         final = (c0 == n),
         y     = ifelse(cal <= c0, y0, NA),
         train = cal <= c0 & !vali,
         vali  = vali,
         test  = if (c0 < n) ifelse(cal > c0, y0, NA))
  })
}

mask_zero_periods <- function(m, y) {
  m[rowSums(y, na.rm = TRUE) == 0, ] <- NA
  m[, colSums(y, na.rm = TRUE) == 0] <- NA
  m
}

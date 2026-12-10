test_that("constant weights reproduce the unweighted decomposition", {
  d <- stats::na.omit(chicago_long[c("real_wage", "age", "education", "female")])
  d$w <- 3 # any constant; weights are scale-invariant

  for (type in c("twofold", "threefold")) {
    for (pooled in c("neumark", "jann")) {
      unweighted <- OaxacaBlinderDecomp(
        real_wage ~ age + education | female, d,
        type = type, pooled = pooled, baseline_invariant = TRUE
      )
      weighted <- OaxacaBlinderDecomp(
        real_wage ~ age + education | female, d,
        type = type, pooled = pooled, baseline_invariant = TRUE,
        weights = "w"
      )
      expect_equal(weighted$overall, unweighted$overall)
      expect_equal(weighted$varlevel, unweighted$varlevel)
      expect_equal(weighted$gaps, unweighted$gaps)
    }
  }
})

test_that("integer weights match duplicating rows", {
  set.seed(123)
  d <- stats::na.omit(chicago_long[c("real_wage", "age", "education", "female")])
  d$w <- sample(1:4, nrow(d), replace = TRUE)
  d_rep <- d[rep(seq_len(nrow(d)), times = d$w), ]

  for (type in c("twofold", "threefold")) {
    weighted <- OaxacaBlinderDecomp(
      real_wage ~ age + education | female, d,
      type = type, baseline_invariant = TRUE, weights = "w"
    )
    replicated <- OaxacaBlinderDecomp(
      real_wage ~ age + education | female, d_rep,
      type = type, baseline_invariant = TRUE
    )
    expect_equal(weighted$overall, replicated$overall)
    expect_equal(weighted$varlevel, replicated$varlevel)
    expect_equal(weighted$gaps, replicated$gaps)
  }
})

test_that("weighted gap and covariate means use the weights", {
  set.seed(456)
  d <- stats::na.omit(chicago_long[c("real_wage", "age", "education", "female")])
  d$w <- runif(nrow(d), 0.5, 3)

  # the internal sum-equals-gap check runs inside OaxacaBlinderDecomp()
  fit <- OaxacaBlinderDecomp(
    real_wage ~ age + education | female, d,
    type = "threefold", baseline_invariant = TRUE, weights = "w"
  )
  unweighted <- OaxacaBlinderDecomp(
    real_wage ~ age + education | female, d,
    type = "threefold", baseline_invariant = TRUE
  )

  group_a <- d$female == fit$meta$group_levels[1]
  group_b <- d$female == fit$meta$group_levels[2]

  # gap is the difference in weighted outcome means
  ey_a <- weighted.mean(d$real_wage[group_a], d$w[group_a])
  ey_b <- weighted.mean(d$real_wage[group_b], d$w[group_b])
  expect_equal(fit$gaps$EY_a, ey_a)
  expect_equal(fit$gaps$EY_b, ey_b)
  expect_equal(fit$gaps$gap, ey_a - ey_b)

  # covariate means are weighted
  expect_equal(
    fit$varlevel["age", "EX_a"],
    weighted.mean(d$age[group_a], d$w[group_a])
  )
  expect_equal(
    fit$varlevel["age", "EX_b"],
    weighted.mean(d$age[group_b], d$w[group_b])
  )

  # components add up to the gap
  expect_equal(
    sum(fit$varlevel[c("endowments", "coefficients", "interaction")]),
    fit$gaps$gap
  )

  # and weighting actually changes the answer
  expect_false(isTRUE(all.equal(fit$gaps$gap, unweighted$gaps$gap)))
})

test_that("weights are validated", {
  d <- stats::na.omit(chicago_long[c("real_wage", "age", "education", "female")])
  d$w <- 1
  fml <- real_wage ~ age + education | female

  expect_error(OaxacaBlinderDecomp(fml, d, weights = "not_a_column"))
  expect_error(OaxacaBlinderDecomp(fml, d, weights = c("w", "w")))
  expect_error(OaxacaBlinderDecomp(fml, d, weights = 1))

  d_chr <- d
  d_chr$w <- "a"
  expect_error(OaxacaBlinderDecomp(fml, d_chr, weights = "w"), "numeric")

  d_neg <- d
  d_neg$w[1] <- -1
  expect_error(OaxacaBlinderDecomp(fml, d_neg, weights = "w"), "non-negative")

  d_na <- d
  d_na$w[1] <- NA
  expect_error(OaxacaBlinderDecomp(fml, d_na, weights = "w"), "non-missing")
})

test_that("weights work with bootstraps and are reported in output", {
  set.seed(789)
  d <- stats::na.omit(chicago_long[c("real_wage", "age", "education", "female")])
  d$w <- runif(nrow(d), 0.5, 3)

  fit <- OaxacaBlinderDecomp(
    real_wage ~ age + education | female, d,
    weights = "w", n_bootstraps = 5
  )
  expect_false(is.null(fit$bootstraps))
  expect_equal(fit$meta$weights, "w")
  expect_output(print(fit), "Weights: w")
  expect_output(summary(fit), "%wtd")
})

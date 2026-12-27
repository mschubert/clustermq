context("qsys implementations")

avail = Sys.which(c("bsub", "qsub", "sbatch", "fake_scheduler.sh"))
avail = as.list(nchar(avail) != 0)
fx = function(x) x*2

test_that("local, explicit", {
    w = workers(n_jobs=4, qsys_id="local")
    r = Q(fx, x=1:3, workers=w, timeout=10L)
    expect_equal(nrow(w$env()), 0)
    success = w$cleanup()
    expect_equal(r, as.list(1:3*2))
    expect_true(success)
})

test_that("local execution works without any available ports", {
    old = options(clustermq.ports=integer(), clustermq.scheduler="multicore")
    on.exit(options(old))
    fx = function(x) x*2
    r = Q(fx, x=1:3, n_jobs=0, timeout=10L)
    expect_equal(r, as.list(1:3*2))
    options(clustermq.scheduler="local")
    expect_equal(Q(fx, x=1:3), r)
})

test_that("seeds outside the integer range are rejected", {
    expect_error(Q(identity, x=1, seed=.Machine$integer.max + 1, n_jobs=0), "'seed'")
})

test_that("local exports are shared with helpers and leave globals unchanged", {
    stopifnot(!exists(".cmq_test_offset", envir=.GlobalEnv, inherits=FALSE))
    assign(".cmq_test_offset", 10, envir=.GlobalEnv)
    on.exit(rm(".cmq_test_offset", envir=.GlobalEnv))
    helper = function(x) x + .cmq_test_offset
    fx = function(x) .cmq_test_helper(x)
    environment(helper) = .GlobalEnv
    environment(fx) = .GlobalEnv

    r = Q(fx, x=1:2, n_jobs=0, export=list(.cmq_test_helper=helper, .cmq_test_offset=20))
    expect_identical(r, list(21, 22))
    expect_identical(helper(1), 11)
    expect_false(exists(".cmq_test_helper", envir=.GlobalEnv, inherits=FALSE))
    expect_error(Q(helper, x=1, n_jobs=0), ".cmq_test_offset", fixed=TRUE)
})

test_that("local exports preserve captured variables and the original closure", {
    fx = local({
        offset = 10
        function(x) x + offset + .cmq_test_export
    }, envir=new.env(parent=.GlobalEnv))
    r = Q(fx, x=1:2, export=list(.cmq_test_export=20), n_jobs=0)
    expect_identical(r, list(31, 32))
    expect_false(exists(".cmq_test_export", envir=environment(fx), inherits=FALSE))
})

test_that("qsys_multicore", {
    skip_on_os("windows")
    w = workers(n_jobs=4, qsys_id="multicore", reuse=FALSE)
    r = Q(fx, x=1:3, workers=w, timeout=10L)
    expect_equal(r, as.list(1:3*2))
})

test_that("multicore workers do not inherit globals from the parent", {
    skip_on_os("windows")
    stopifnot(!exists(".cmq_test_offset", envir=.GlobalEnv, inherits=FALSE))
    assign(".cmq_test_offset", 10, envir=.GlobalEnv)
    on.exit(rm(".cmq_test_offset", envir=.GlobalEnv))
    fx = function(x) x + .cmq_test_offset
    environment(fx) = .GlobalEnv

    w = workers(n_jobs=1, qsys_id="multicore", reuse=FALSE)
    expect_error(Q(fx, x=1, workers=w, timeout=10L), ".cmq_test_offset", fixed=TRUE)
    expect_identical(fx(1), 11)
})

test_that("multicore workers can use captured variables and explicit exports", {
    skip_on_os("windows")
    fx = local({
        offset = 10
        function(x) x + offset + .cmq_test_export
    }, envir=new.env(parent=.GlobalEnv))

    w = workers(n_jobs=1, qsys_id="multicore", reuse=FALSE)
    r = Q(fx, x=1:2, export=list(.cmq_test_export=20), workers=w, timeout=10L)
    expect_identical(r, list(31, 32))
})

test_that("qsys_multicore with reuse=TRUE", {
    skip_on_os("windows")
    w = workers(n_jobs=4, qsys_id="multicore", reuse=TRUE)
    r = Q(fx, x=1:3, workers=w, timeout=10L)
    success = w$cleanup()
    expect_equal(r, as.list(1:3*2))
    expect_true(success)
})

test_that("qsys_multiprocess (callr)", {
    skip("https://github.com/r-lib/processx/issues/236")

    w = workers(n_jobs=2, qsys_id="multiprocess", reuse=TRUE)
    r = Q(fx, x=1:3, workers=w, timeout=10L)
    success = w$cleanup()
    expect_equal(r, as.list(1:3*2))
    expect_equal(success, TRUE)
})

test_that("qsys_lsf", {
    skip_on_cran()
    skip_if_not(with(avail, bsub))
    skip_if_not(has_cmq())
    skip_if_not(has_connectivity(Sys.info()["nodename"]))
    skip_on_os("windows")
    w = workers(n_jobs=1, qsys_id="lsf", reuse=FALSE)
    r = Q(fx, x=1:3, workers=w, timeout=10L)
    expect_equal(r, as.list(1:3*2))
})

test_that("qsys_sge", {
    skip_on_cran()
    skip_if_not(with(avail, qsub))
    skip_if_not(has_cmq())
    skip_if_not(has_connectivity(Sys.info()["nodename"]))
    skip_on_os("windows")
    w = workers(n_jobs=1, qsys_id="sge", reuse=FALSE)
    r = Q(fx, x=1:3, workers=w, timeout=10L)
    expect_equal(r, as.list(1:3*2))
})

test_that("qsys_slurm", {
    skip_on_cran()
    skip_if_not(with(avail, sbatch))
    skip_if_not(has_cmq())
    skip_if_not(has_connectivity(Sys.info()["nodename"]))
    skip_on_os("windows")
    w = workers(n_jobs=1, qsys_id="slurm", reuse=FALSE)
    r = Q(fx, x=1:3, workers=w, timeout=10L)
    expect_equal(r, as.list(1:3*2))
})

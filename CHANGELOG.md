# Changelog

## 2.1.1 (unreleased)

### Changed

- Packaging migrated from `setup.py`/`requirements*.txt` to `pyproject.toml`
  (`uv_build` backend) with `uv.lock`.
- Minimum `selenium` version raised to `>=4.6` (selenium-manager resolves
  browser drivers automatically).
- `Pillow` and `ipython` moved to optional extras: `xpathwebdriver[images]`
  and `xpathwebdriver[shell]`.
- CI modernized: GitHub Actions matrix over Python 3.9–3.13 using `uv`,
  headless Chrome (no xvfb), and proper test exit-code propagation.

### Fixed

- `webdriver_headless` now works without requiring a browser profile, and
  browser `options` are no longer leaked between webdriver instances through
  the shared `webdriver_browser_kwargs` default.
- `get_url()` verifies the final URL and retries when an in-flight navigation
  (e.g. form submission) makes chromedriver return on the wrong page — fixes
  intermittent test failures.
- Test suite no longer ships inside the distributed package
  (`xpathwebdriver_tests` was included by `find_packages()`).
- `xpathshell` is now a proper `console_scripts` entry point.

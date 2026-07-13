---
title: C++ implementation of the pixelmatch library
route: /2022/07/31/pixelmatch-cpp17
kind: post
date: 2022-07-31
summary: A C++17 port of pixelmatch with full test coverage and fuzz testing.
---

I wanted a simple way to do image comparisons on one of my other projects, so I ported the [pixelmatch](https://github.com/mapbox/pixelmatch) library to C++17.

- https://github.com/jwmcglynn/pixelmatch-cpp17

## Example output

| expected | actual | diff |
| --- | --- | --- |
| ![](https://github.com/jwmcglynn/pixelmatch-cpp17/raw/main/tests/testdata/4a.png) | ![](https://github.com/jwmcglynn/pixelmatch-cpp17/raw/main/tests/testdata/4b.png) | ![1diff](https://github.com/jwmcglynn/pixelmatch-cpp17/raw/main/tests/testdata/4diff.png) |
| ![](https://github.com/jwmcglynn/pixelmatch-cpp17/raw/main/tests/testdata/3a.png) | ![](https://github.com/jwmcglynn/pixelmatch-cpp17/raw/main/tests/testdata/3b.png) | ![1diff](https://github.com/jwmcglynn/pixelmatch-cpp17/raw/main/tests/testdata/3diff.png) |
| ![](https://github.com/jwmcglynn/pixelmatch-cpp17/raw/main/tests/testdata/6a.png) | ![](https://github.com/jwmcglynn/pixelmatch-cpp17/raw/main/tests/testdata/6b.png) | ![1diff](https://github.com/jwmcglynn/pixelmatch-cpp17/raw/main/tests/testdata/6diff.png) |

The library itself is a straightforward port, written using modern C++ infrastructure and a polyfill for the C++20 `std::span`, and with additional infrastructure such as:

- Additional tests to reach 100% code coverage.
- Fuzz tests.

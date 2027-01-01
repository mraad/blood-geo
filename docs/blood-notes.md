# Notes on Blood

Written with version 0.0.25. The project now uses 0.0.30, and these points weren't all tested again there.

Reported to the Blood project as feature requests:
[#10846](https://github.com/anomalyco/blood/issues/10846) (lint for `x += f(mut x)`),
[#10847](https://github.com/anomalyco/blood/issues/10847) (more rows from `blood profile --sample`),
[#10848](https://github.com/anomalyco/blood/issues/10848) (robust `orient2d`) and
[#10849](https://github.com/anomalyco/blood/issues/10849) (static R-tree). Others had already reported slow comprehensions (#2467),
lost error detail (#8842) and changes to the result of a call (#2712).

- **A list comprehension is slow in a hot loop.** `[f64_at(body, 8 * i) for i in 0..n]` made WKB load take 3.0 ms. `Vec.with_capacity`
  and `push` took about 1.0 ms, `Vec.filled` and `xs[i] = ..` about 0.7 ms. The cause was not examined.
- **The result of a call can't be changed in place.** `b.slice_mut(i, i + 1)[0] = 255` is refused (`invalid_place`), and so is
  `mut xy.view_of_mut()` as an argument in a loop. Turn `Bytes` into a `Vec<u8>` and write by index.
- **An uncaught failure prints only its type.** A missing file gives `blood failure: std.sys.IoError`, with no path.
- **A failed build leaves the old program in place.** Check the exit code before you time or test it.
- **Linking Homebrew's GEOS warns** that the library was built for a newer macOS. It has no effect here.
- `std.f64.min` is not the `std::min` of C++ for a NaN. `robust.blood` has its own `least` and `greatest`.
- **`at += 16 * next(b, mut at)?` loses the change that `next` makes to `at`.** The old value is read before the call. No diagnostic warns
  about it. Put the call on a line of its own.
- **`try` wraps one error type only.** A public function with two types in `fails` is awkward to call, so `geo` has one: `RelateError`.
- **`@inline` refuses a function that calls its block in several places** (#8283). Without `@inline` it builds.
- **In a generic function `v[i]` is a view, also for `T: std.Copy`** (#1273). Write `v[i].clone()`.
- **A struct can borrow** with `view T` fields. The engine uses this to share a prepared geometry.
- **`if try f() is .Ok(v)` says that `v` is unbound** ([#2548](https://github.com/anomalyco/blood/issues/2548)). Write `(try f())`, or name the result first.
- **`sort_by` is slower than a plain merge sort for many small records** ([#2543](https://github.com/anomalyco/blood/issues/2543)): 28 % slower at 10,000 records of
  24 bytes and 46 % at 100,000, on random data. Up to 1,000 it is as fast or faster.
- **`--pgo use=` needs one merged file** ([#10954](https://github.com/anomalyco/blood/issues/10954)), not the folder that `--pgo generate=` fills: `xcrun llvm-profdata merge -o p.profdata prof/*.profraw`. It made the
  benchmark about 5 % faster. The profile gets old when the code changes, so the build here doesn't use it.
- **`blood profile --static` lists each copy of a generic function** as an equal finding ([#10955](https://github.com/anomalyco/blood/issues/10955)).
- **Windows works**, although Blood calls it experimental ([our note](https://github.com/anomalyco/blood/issues/187#issuecomment-8162966778)): check, tests, builds and answers, without a change in the code. It needs the Visual Studio
  Build Tools, and Clang and `lld-link` on the `PATH`.
- **Versions 0.0.26 and 0.0.28** need no change in this project, and give the same answers at the same speed (reports: [0.0.26](../results/blood-0.0.26.md), [0.0.28](../results/blood-0.0.28.md)).
- **`blood profile --sample` shows 5 functions.** `--folded FILE` writes all stacks.

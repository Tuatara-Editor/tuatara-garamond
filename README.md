# garamond

Read the manual:
[tuatara-editor.github.io/tuatara-garamond](https://tuatara-editor.github.io/tuatara-garamond/).

One space or two after a full stop, kept by the document itself.

How far apart sentences are is a property of a document, so the document says
it in its own `Local Variables:` block. A file that says nothing is left alone.
Typing, filling and the sentence commands then follow the spacing the file asks
for. One of the Tuatara project's packages, not part of the editor.

The manual says how to set the spacing of a buffer and change a text to match,
what typing does and where a second space goes, and lists every command and
setting.

<picture>
  <source media="(prefers-color-scheme: light)" srcset="media/garamond-light.gif">
  <img alt="A field note that says its sentences are two spaces apart, the gaps after full stops made two, a typed single space made two, and then the whole note made one space again." src="media/garamond.gif">
</picture>

## What it needs

- Tuatara 0.90.65 or later.
- No other program.

## Installing it, step by step

1. **Trust the key that signs the package.** The package is signed, and Tuatara
   takes it only when the key is in your keyring. This is done once for all
   Tuatara-Editor packages. In a terminal, on the machine or in the container
   where Tuatara runs, fetch the key and look at it:

   ```sh
   curl -fsS https://github.com/YardQuit.gpg -o ~/yardquit.asc
   gpg --show-keys ~/yardquit.asc
   ```

   The fingerprint it shows must be this one, which gpg prints without the
   spaces:

   ```text
   9938 B239 826B 8623 8AF8 FCD8 174D 492D DF3F 6B9D
   ```

   If it is another, stop. If it is this one, import the key:

   ```sh
   gpg --import ~/yardquit.asc
   ```

   If Tuatara has already refused the package for want of the key, run
   `M-x package-update` after the import.
2. **Open your init file**: in Tuatara press `C-x C-f`, type
   `~/.config/tuatara/init.lisp` and press `RET`.
3. **Add this line** to it:

   ```lisp
   (load-package "garamond" :source "https://github.com/Tuatara-Editor/tuatara-garamond")
   ```

4. **Save** with `C-x C-s`, **quit** with `C-x C-c`, and **start Tuatara
   again**. Answer `y` when it asks whether to load garamond; it asks once.
5. **Check it**: open a file with a `Local Variables:` block saying
   `sentence-end-double-space: t`; the mode line shows `2S`.

## On a machine without internet

Tuatara compiles the package itself, so only fetching it needs the internet.
On a machine with internet:

```sh
git clone https://github.com/Tuatara-Editor/tuatara-garamond
git -C tuatara-garamond verify-commit HEAD
```

The second command checks who signed the last commit. It needs the key from the
installing steps in the keyring of this machine too. Copy `~/yardquit.asc` along
with the directory, to check it on the other machine the same way.

Copy the directory to the other machine, for instance to
`~/tuatara-packages/tuatara-garamond`, and name it in the init file:

```lisp
(load-package "garamond" :source "~/tuatara-packages/tuatara-garamond")
```

Carrying over the compiled files as well, so the other machine skips the
compiling, is in Tuatara's manual, under Packages, "On a machine without
internet".

## Credits

Made from garamond, by Michael A Jones:
[github.com/YardQuit/garamond](https://github.com/YardQuit/garamond).

## Licence

GPL-3.0-or-later; see `LICENSE` at the top of this repository.

## Working on it

```sh
tools/test.sh
```

runs its tests against a Tuatara source tree: `../tuatara` beside this
repository, or `../../tuatara` beside the directory it is in, unless
`TUATARA_SOURCE` names another. How a package is laid out and which of
Tuatara's names it may use are in Tuatara's
[HACKING.org](https://github.com/Tuatara-Editor/tuatara/blob/main/HACKING.org);
bug reports, ideas and how changes are made in
[CONTRIBUTING.md](CONTRIBUTING.md). The manual's source is in `doc/manual/`;
`tools/manual-html.sh` in a Tuatara tree, given this repository's directory,
makes its pages.

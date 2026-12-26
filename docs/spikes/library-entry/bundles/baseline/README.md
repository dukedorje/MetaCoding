# Register

A small offline example of two rules for saving an integer under an integer rank.
The store starts empty. This folder is meant to be read next to `common/`.

## Files

- `common/register.py` defines `step` and `run`.
- `common/examples.txt` lists six sequences and the flags, final pair, and values after each write.

`strict` stores a write when the store is empty or the new rank is greater than the current rank.
`tie` stores a write when the store is empty or the new rank is greater than or equal to the current rank.
Otherwise the store stays as it is, and the call reports false.

## Run

From a directory that contains `common/register.py`:

```sh
python3 -c 'import common.register as r; print(r.run("strict", [(10,7),(10,7)]))'
```

That retry prints flags true then false, final pair `(10, 7)`, and values `7` then `7`.
The same writes under `tie` print true then true, with the same final pair.
The other four lines in `examples.txt` are the rest of the checked sequences.

Python 3 is enough. There is no network step and no third-party package.

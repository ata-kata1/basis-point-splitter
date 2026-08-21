# Gas and storage notes

- Recipient data is stored in `Recipient[] private _recipients`; each entry holds an address and a basis-point share.
- `_shareIndexPlusOne` maps an address to a 1-based index, so duplicate recipients are rejected during replacement.
- `replaceRecipients` clears old indexes before appending the new table, keeping repeated replacements predictable.
- `split()` performs one external call per positive share. Rounding dust stays in the contract and does not trigger a transfer.
- `previewSplit` is read-only and intended for off-chain estimation before submitting a transaction.
- `sweepDust` is owner-only and sends the entire contract balance to a chosen address.
- `receive()` routes plain transfers through the same split path, so integrations can send ETH without calling `split()` explicitly.
- Pausing blocks both `split()` and plain transfers while leaving view helpers available.

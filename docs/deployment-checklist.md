# Deployment checklist

1. Compile with solc >= 0.8.20 and confirm the ABI contains `split`, `shares`, and `previewSplit`.
2. Prepare a recipient list whose basis-point shares sum to exactly 10,000.
3. Deploy with the recipient arrays; the constructor rejects empty lists, duplicates, zero addresses, and zero shares.
4. Verify the deployed owner is the intended multisig or operations account.
5. Confirm `totalSharesBps()` returns 10,000 and `recipientCount()` matches the list.
6. Call `previewSplit(1 ether)` and compare amounts against the intended allocation.
7. Send a small test value through `split()` and confirm each recipient receives the expected amount.
8. Record the rounding dust policy and decide who may call `sweepDust`.
9. Pause the contract if recipient changes need a review window.
10. Publish the ABI artifact and deployment address in the project release notes.

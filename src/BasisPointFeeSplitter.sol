// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/// @title Basis Point Fee Splitter
/// @notice Distributes incoming ETH to a fixed recipient list using basis-point shares.
/// @dev Shares must total 10_000 basis points. Rounding dust remains in the contract.
contract BasisPointFeeSplitter {
    uint256 public constant BPS_DENOMINATOR = 10_000;

    struct Recipient {
        address payable account;
        uint256 shareBps;
    }

    address public owner;
    bool public paused;
    uint256 public totalSharesBps;
    uint256 public totalReceived;
    uint256 public totalDistributed;

    Recipient[] private _recipients;
    mapping(address => uint256) private _shareIndexPlusOne;

    event OwnershipTransferred(address indexed previousOwner, address indexed newOwner);
    event RecipientsReplaced(uint256 indexed count, uint256 totalBps);
    event ShareUpdated(address indexed account, uint256 previousBps, uint256 newBps);
    event Split(address indexed caller, uint256 amount, uint256 distributed, uint256 dust);
    event DustSwept(address indexed caller, address indexed to, uint256 amount);
    event Paused(address indexed account);
    event Unpaused(address indexed account);

    error NotOwner(address caller);
    error PausedState();
    error NotPausedState();
    error ZeroAddress();
    error InvalidShare(uint256 shareBps);
    error InvalidTotal(uint256 totalBps);
    error LengthMismatch();
    error DuplicateRecipient(address account);
    error UnknownRecipient(address account);
    error NoRecipients();
    error NoValue();
    error TransferFailed(address account, uint256 amount);
    error SweepFailed(address to, uint256 amount);

    modifier onlyOwner() {
        if (msg.sender != owner) revert NotOwner(msg.sender);
        _;
    }

    modifier whenNotPaused() {
        if (paused) revert PausedState();
        _;
    }

    modifier whenPaused() {
        if (!paused) revert NotPausedState();
        _;
    }

    constructor(address payable[] memory accounts, uint256[] memory sharesBps) {
        if (accounts.length == 0) revert NoRecipients();
        if (accounts.length != sharesBps.length) revert LengthMismatch();
        owner = msg.sender;
        _replaceRecipients(accounts, sharesBps);
        emit OwnershipTransferred(address(0), msg.sender);
    }

    receive() external payable {
        if (msg.value == 0) revert NoValue();
        _split(msg.value);
    }

    /// @notice Splits the attached ETH according to current basis-point shares.
    /// @return distributed Total amount sent to recipients.
    /// @return dust Remainder left in the contract from integer division.
    function split() external payable whenNotPaused returns (uint256 distributed, uint256 dust) {
        if (msg.value == 0) revert NoValue();
        return _split(msg.value);
    }

    /// @notice Replaces the full recipient list and share table.
    function replaceRecipients(address payable[] calldata accounts, uint256[] calldata sharesBps)
        external
        onlyOwner
    {
        if (accounts.length == 0) revert NoRecipients();
        if (accounts.length != sharesBps.length) revert LengthMismatch();
        _replaceRecipients(accounts, sharesBps);
    }

    /// @notice Updates one recipient share and requires the total to remain 10,000 bps.
    function setShare(address payable account, uint256 shareBps) external onlyOwner {
        if (account == address(0)) revert ZeroAddress();
        if (shareBps == 0) revert InvalidShare(shareBps);
        uint256 indexPlusOne = _shareIndexPlusOne[account];
        if (indexPlusOne == 0) revert UnknownRecipient(account);
        uint256 index = indexPlusOne - 1;
        uint256 previous = _recipients[index].shareBps;
        uint256 nextTotal = totalSharesBps - previous + shareBps;
        if (nextTotal != BPS_DENOMINATOR) revert InvalidTotal(nextTotal);
        _recipients[index].shareBps = shareBps;
        totalSharesBps = nextTotal;
        emit ShareUpdated(account, previous, shareBps);
    }

    function pause() external onlyOwner whenNotPaused {
        paused = true;
        emit Paused(msg.sender);
    }

    function unpause() external onlyOwner whenPaused {
        paused = false;
        emit Unpaused(msg.sender);
    }

    function transferOwnership(address newOwner) external onlyOwner {
        if (newOwner == address(0)) revert ZeroAddress();
        emit OwnershipTransferred(owner, newOwner);
        owner = newOwner;
    }

    /// @notice Returns recipients, their basis-point shares, and the current total.
    function shares()
        external
        view
        returns (address payable[] memory accounts, uint256[] memory sharesBps, uint256 totalBps)
    {
        uint256 length = _recipients.length;
        accounts = new address payable[](length);
        sharesBps = new uint256[](length);
        for (uint256 i = 0; i < length; i++) {
            Recipient storage recipient = _recipients[i];
            accounts[i] = recipient.account;
            sharesBps[i] = recipient.shareBps;
        }
        totalBps = totalSharesBps;
    }

    /// @notice Previews the exact transfers for a hypothetical value.
    function previewSplit(uint256 amount)
        external
        view
        returns (address payable[] memory accounts, uint256[] memory amounts, uint256 dust)
    {
        uint256 length = _recipients.length;
        accounts = new address payable[](length);
        amounts = new uint256[](length);
        uint256 allocated;
        for (uint256 i = 0; i < length; i++) {
            Recipient storage recipient = _recipients[i];
            uint256 share = (amount * recipient.shareBps) / BPS_DENOMINATOR;
            accounts[i] = recipient.account;
            amounts[i] = share;
            allocated += share;
        }
        dust = amount - allocated;
    }

    function recipientCount() external view returns (uint256) {
        return _recipients.length;
    }

    function shareOf(address account) external view returns (uint256) {
        uint256 indexPlusOne = _shareIndexPlusOne[account];
        if (indexPlusOne == 0) return 0;
        return _recipients[indexPlusOne - 1].shareBps;
    }

    /// @notice Sends accumulated rounding dust to a chosen address.
    function sweepDust(address payable to) external onlyOwner returns (uint256 amount) {
        if (to == address(0)) revert ZeroAddress();
        amount = address(this).balance;
        if (amount == 0) revert NoValue();
        (bool ok, ) = to.call{value: amount}('');
        if (!ok) revert SweepFailed(to, amount);
        emit DustSwept(msg.sender, to, amount);
    }

    function _split(uint256 amount) internal returns (uint256 distributed, uint256 dust) {
        if (paused) revert PausedState();
        uint256 length = _recipients.length;
        if (length == 0) revert NoRecipients();
        for (uint256 i = 0; i < length; i++) {
            Recipient storage recipient = _recipients[i];
            uint256 share = (amount * recipient.shareBps) / BPS_DENOMINATOR;
            if (share == 0) continue;
            distributed += share;
            (bool ok, ) = recipient.account.call{value: share}('');
            if (!ok) revert TransferFailed(recipient.account, share);
        }
        dust = amount - distributed;
        totalReceived += amount;
        totalDistributed += distributed;
        emit Split(msg.sender, amount, distributed, dust);
    }

    function _replaceRecipients(address payable[] memory accounts, uint256[] memory sharesBps) internal {
        for (uint256 i = 0; i < _recipients.length; i++) {
            delete _shareIndexPlusOne[_recipients[i].account];
        }
        delete _recipients;
        uint256 total;
        for (uint256 i = 0; i < accounts.length; i++) {
            address payable account = accounts[i];
            uint256 share = sharesBps[i];
            if (account == address(0)) revert ZeroAddress();
            if (share == 0) revert InvalidShare(share);
            if (_shareIndexPlusOne[account] != 0) revert DuplicateRecipient(account);
            _shareIndexPlusOne[account] = _recipients.length + 1;
            _recipients.push(Recipient({account: account, shareBps: share}));
            total += share;
        }
        if (total != BPS_DENOMINATOR) revert InvalidTotal(total);
        totalSharesBps = total;
        emit RecipientsReplaced(accounts.length, total);
    }
}

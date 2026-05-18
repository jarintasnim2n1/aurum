// SPDX-License-Identifier: MIT
pragma solidity 0.8.20;

library Events{
    event AdminAdded(address indexed admin);
    event AdminRemoved(address indexed admin);
    event OwnerChanged(address indexed oldOwner, address indexed newOwner);
    event ProjectCreated(uint256 indexed projectId, string name, address indexed admin, uint256 timestamp);
    event ProjectActivated(uint256 indexed projectId, uint256 timestamp);
    event ProjectPaused(uint256 indexed projectId, uint256 timestamp);
    event InvestmentCreated(uint256 indexed investmentId, uint256 indexed projectId, address indexed investor, uint256 amount, uint256 timestamp);
    event InvestmentFinalized(uint256 indexed investmentId, address indexed investor, uint256 tokenAmount, string settlementTxHash, uint256 timestamp);
    event DistributionCreated(uint256 indexed epochId, uint256 indexed projectId, uint256 totalProfit, uint256 timestamp);
    event DistributionExecuted(uint256 indexed epochId, address indexed investor, uint256 entitlement, uint256 timestamp);
    event GlobalPauseToggled(bool paused, address indexed by, uint256 timestamp);
    event EmergencyWithdraw(address indexed token, address indexed to, uint256 amount, address indexed by, uint256 timestamp);
    
    // Multi-Sig Events
    event MultiSigSetup(address[] owners, uint256 required, uint256 timestamp);
    event TransactionProposed(bytes32 indexed txHash, address indexed proposer, address target, uint256 value, bytes data);
    event TransactionConfirmed(bytes32 indexed txHash, address indexed confirmer);
    event TransactionExecuted(bytes32 indexed txHash);
}
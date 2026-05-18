// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

library Errors{
    //Authorization error

error Unauthorization();
error NotAdmin();
error NotSuperAdmin();
error AlreadyAdmin();
//Investment error
error BelowMinimumInvestment();
error AboveMaximumInvestment();
error SubscriptionWindow();
error supplyCapReached();
error ProjectPaused();
error InvestmentNotFound();
error AlreadySettled();

//wallet error
error WalletNotVerified();
error EmailNotVerified();
error PhoneNotVerified();
error InvalidSignature();

//Distribution error
error DistributionNotActive();
error DistributionAlreadyExecuted();
error NoProfitToDistribute();
error InvalidRecordDate();

//Token error
error TransferNottAllowed();
error LockUpPeriodAtive();
error InSufficientToken();

//math error
error ArithmeticOverflow();
error InvalidAmount();

//Project error
error ProjectNotFound();
error ProjectAlreadyActive();
error InvalidProjectStatus();
}
// SPDX-License-Identifier: MIT
pragma solidity 0.8.20;

library DataTypes{

    //enum 
    enum ProjectStatus{Draft, Active, Paused, Completed, Cancelled}
    enum InvestmentStatus{Pending, Settled, Allocated, Failed}
    enum DistributionStatus{Created, Processing, Executed, Cancelled}

    struct Project{
        uint256 id;
        address admin;
        address tokenAddress;
        address treasuryWallet;
        string name;
        string symbol;
        uint256 supplyCap;
        uint256 currentSupply;
        uint256 minInvestment;
        uint256 maxInvestment;
        uint256 lockupPeriod;
        uint256 subscriptionStart;
        uint256 subscriptionEnd;
        ProjectStatus status;
        uint256 createdAt;
        uint256 updatedAt;
    }

    struct Investment{
        uint256 id;
        uint256 projectId;
        address investor;
        uint256 amount; //investor amount
        uint256 tokenAmount;
        InvestmentStatus status;
        uint256 createdAt;
        uint256 updatedAt;
    }

   struct Distribution{
   uint256 id;
   uint256 projectId;
   uint256 totalProfit;
   address payableAsset;
   uint256 recordDate;
   uint256 totalSupplyAtRecord;
   DistributionStatus status;
   address createdBy;
   uint256 executedAt;
   }
    struct Payout{
        uint256 payoutId;
        uint256 epochId;
        address investor;
        uint256 tokenHolding;
        uint256 entitlement;
        bool isPaid;
        uint256 paidAt;
    }
     struct Session {
        bool isActive;
        uint256 expiresAt;
    }

    struct MultiSigConfig{
        address[] signers;
        uint256 requiredSignatures;
        mapping(bytes32 => mapping(address=>bool)) confirmations;
        mapping(bytes32 =>bool) executed;
        address target;
        bytes data;
        uint256 value;
    }
} 
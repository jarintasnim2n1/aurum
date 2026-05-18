// SPDX-License-Identifier: MIT
pragma solidity 0.8.20;

import "@openzeppelin/contracts/access/AccessControl.sol";
import "@openzeppelin/contracts/security/Pausable.sol";
import "@openzeppelin/contracts/security/ReentrancyGuard.sol";
import "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";
import {Errors} from "libraries/Errors.sol";
import {DataTypes} from "libraries/DataTypes.sol";
import {RestrictedToken} from "interface/RestrictedToken.sol";
import {Events} from "libraries/Events.sol";

contract AurumchainCore is AccessControl, Pausable, ReentrancyGuard{
    using SafeERC20 for IERC20;

 
// user verification struct
struct UserVerification{
    address wallet;
    string email;
    string phone;
    bool emailVerified;
    bool phoneVerified;
    bytes32 emailHash;
    bytes32 phoneHash;
    uint256 registeredAt;
    uint256 lastLoginAt;
    bool isActive;
}

//state variable
//Admin

address public owner;
mapping(address => bool ) public isAdmin;
address[] public adminList;

//multi-sig

mapping(bytes32 =>DataTypes.MultiSigConfig) public pendingTransactions;
address[] public multiSigOwners;
uint256 public requiredSignatures;
mapping (address =>bool) public isMultiSigOwner;

// mapping
mapping(uint256 =>DataTypes.Project) public projects;
uint256 public projectCounter= 1;

//investment
mapping(uint256=>DataTypes.Investment) public investments;
mapping(address=>uint256[]) public userInvestments;
mapping(uint256=>uint256[]) public projectInvestments;
uint256 public investmentCounter=1;

//distribution
mapping(uint256=>DataTypes.Distribution) public distributions;
mapping(uint256=>mapping(address=>DataTypes.Payout)) public payouts;
uint256 public distributionCounter=1;

//Token & Usdc
mapping(uint256=>address) public projectToken;
address public usdcAddress;

//global pause
bool public globalPaused;

//modifiers
modifier onlyOwner(){
    require(msg.sender== owner,"only owner");
    _;
}
 
 modifier onlyAdmin(){
    require(isAdmin[msg.sender]|| msg.sender== owner, "Not admin");
    _;
 }

 modifier onlyMultiSigOwner(){
    require(isMultiSigOwner[msg.sender], "not multiSigOwner");
    _;
 }
//  modifier whenNotPaused() override {
//     require(!globalPaused && !paused(), "Platform paused");
//     _;
//  }

modifier whenNotPaused() override {
    require(!paused(), "Pausable: paused");  
    require(!globalPaused, "Platform paused");  
    _;
}

 modifier projectExists(uint256 _projectId){
    require(projects[_projectId].id !=0, "project not found");
    _;
 }

 constructor(address _usdcAddress){
    owner= msg.sender;
    isAdmin[msg.sender]=true;
    adminList.push(msg.sender);
    usdcAddress=_usdcAddress;

    multiSigOwners.push(msg.sender);
    requiredSignatures=1;
    isMultiSigOwner[msg.sender]=true;

    emit Events.OwnerChanged(address(0), msg.sender);
    emit Events.AdminAdded(msg.sender);
    emit Events.MultiSigSetup(multiSigOwners,1, block.timestamp);
 }

// admin management

function addAdmin(address _admin) external onlyOwner{
    require(!isAdmin[_admin], "Already admin");
    isAdmin[_admin]=true;
    adminList.push(_admin);
    emit Events.AdminAdded(_admin);
}

function removeAdmin(address _admin) external onlyOwner{
    require(isAdmin[_admin], "Not an admin");
    require(_admin !=owner,"can't remove owner");
    isAdmin[_admin]=false;
    emit Events.AdminRemoved(_admin);
}

function getAllAdmin() external view returns(address[] memory){
    return adminList;
}

//multiSig function

function setupMultiSig(address[] memory _owners, uint256 _required) external onlyOwner{
    require(_owners.length>=_required, "Invalid config");
    require(_required>0,"Required at least 1");
    require(_owners.length<=5, "Max 5 owners");
//remove old owner

for(uint256 i=0;i<multiSigOwners.length; i++){
    isMultiSigOwner[multiSigOwners[i]]=false;
}
multiSigOwners=_owners;
requiredSignatures= _required;
for(uint256 i=0;i<_owners.length; i++){
      require(_owners[i] != address(0), "Invalid owner address");
            isMultiSigOwner[_owners[i]] = true;
}
 emit Events.MultiSigSetup(_owners, _required, block.timestamp);
}

function proposeTransaction(address _target, bytes memory _data, uint256 _value) public onlyMultiSigOwner returns(bytes32){
    bytes32 txHash= keccak256(abi.encodePacked(_target,_data, _value, block.number,block.timestamp,msg.sender));
    require(pendingTransactions[txHash].signers.length==0, "Transaction exist");

    DataTypes.MultiSigConfig storage config= pendingTransactions[txHash];
    config.signers=multiSigOwners;
    config.requiredSignatures=requiredSignatures;
    config.target=_target;
    config.data=_data;
    config.value=_value;
    config.confirmations[txHash][msg.sender]=true;
    emit Events.TransactionProposed(txHash, msg.sender, _target, _value, _data);
    return txHash;
}

function confirmTransaction(bytes32 _txHash)external onlyMultiSigOwner{
    DataTypes.MultiSigConfig storage config= pendingTransactions[_txHash];
    require(config.signers.length>0, "Tx not found");
    require(!config.executed[_txHash],"Already executed");
    require(!config.confirmations[_txHash][msg.sender], "Already confirmed");

    config.confirmations[_txHash][msg.sender]=true;
    emit Events.TransactionConfirmed(_txHash, msg.sender);

uint256 count= _getConfirmationCount(config, _txHash);
if(count>= config.requiredSignatures){
    _executeTransaction(_txHash);
}
}
function _getConfirmationCount(DataTypes.MultiSigConfig storage config, bytes32 _txHash) private  view returns(uint256){
    uint256 count=0;
    for(uint256 i=0;i<config.signers.length; i++){
        if(config.confirmations[_txHash][config.signers[i]])count++;
    }
    return count;
}

function _executeTransaction(bytes32 _txHash) internal{
    DataTypes.MultiSigConfig storage config= pendingTransactions[_txHash];
    require(!config.executed[_txHash],"Already executed");
    uint256 count= _getConfirmationCount(config, _txHash);
    require(count>= config.requiredSignatures,"Not enough confirmations");
    config.executed[_txHash]=true;
    (bool success,)= config.target.call{value: config.value}(config.data);
    require(success, "Excution failed");
    emit Events.TransactionExecuted(_txHash);
}

function hasConfirmed(bytes32 _txHash, address _signer) external view returns(bool){
    return pendingTransactions[_txHash].confirmations[_txHash][_signer];
}

function getTransactionDetails(bytes32 _txHash) external view returns(
    address target, uint256 value, bool executed, uint256 confirmations, uint256 required
){
    DataTypes.MultiSigConfig storage config= pendingTransactions[_txHash];
    uint256 count=0;
    for(uint256 i=0; i<config.signers.length;i++){
        if(config.confirmations[_txHash][config.signers[i]])count++;
    }

    return (config.target, config.value, config.executed[_txHash], count, config.requiredSignatures);
}

function getMultiSigOwners() external view returns(address[] memory){
    return multiSigOwners;
}
function getRequiredSignatures() external view returns(uint256){
    return requiredSignatures;
}

// token factory

 function createToken(string memory _name, string memory _symbol) internal returns(address){
    RestrictedToken newToken = new RestrictedToken(_name, _symbol);
    return address(newToken);
 }
//  project management
function createProject(
    string memory _name,
    string memory _symbol,
    address _treasuryWalet,
    uint256 _supplyCap,
    uint256 _minInvestment,
    uint256 _maxInvestment,
    uint256 _lockupPeriod,
    uint256 _subscriptionDurationDays
 ) external onlyAdmin returns (uint256 projectId, 
 address tokenAddress){
    tokenAddress =createToken(_name, _symbol);
    projectId= projectCounter++;
    projects[projectId]= DataTypes.Project({
        id: projectId,
        admin:msg.sender,
        name: _name,
        symbol: _symbol,
        tokenAddress: tokenAddress,
        treasuryWallet: _treasuryWalet,
        supplyCap: _supplyCap,
        currentSupply: 0,
        minInvestment: _minInvestment,
        maxInvestment: _maxInvestment,
        lockupPeriod: _lockupPeriod,
        subscriptionStart:block.timestamp,
        subscriptionEnd: block.timestamp + (_subscriptionDurationDays * 1 days),
        status: DataTypes.ProjectStatus.Draft,
        createdAt: block.timestamp,
        updatedAt:block.timestamp
    });
  projectToken[projectId]=tokenAddress;
  emit Events.ProjectCreated(projectId, _name, tokenAddress, block.timestamp);
  return (projectId, tokenAddress);
} 
function activateProject(uint256 _projectId) external onlyAdmin projectExists(_projectId){
    projects[_projectId].status= DataTypes.ProjectStatus.Active;
    emit Events.ProjectActivated(_projectId, block.timestamp);
}
function pauseProject(uint256 _projectId) external onlyAdmin projectExists(_projectId){
    projects[_projectId].status= DataTypes.ProjectStatus.Paused;
    emit Events.ProjectPaused(_projectId, block.timestamp);
}

function completeProject(uint256 _projectId) external  onlyAdmin projectExists(_projectId){
    projects[_projectId].status= DataTypes.ProjectStatus.Completed;
}
function getProject(uint256 _projectId) external view projectExists(_projectId)returns(DataTypes.Project memory){
    return projects[_projectId];
}

function getActiveProjects() external view returns (DataTypes.Project[] memory){
 uint256 count =0;
  for(uint256 i=0; i<projectCounter; i++){
    if(projects[i].status== DataTypes.ProjectStatus.Active){
        count++;
    }
  } 

 DataTypes.Project[] memory activeProjects= new DataTypes.Project[](count);

 uint256 index=0;
 for(uint256 i=1;i<projectCounter; i++){
    if(projects[i].status == DataTypes.ProjectStatus.Active){
        activeProjects[index++]= projects[i];
    }
}
return activeProjects;
}

function getAllProjects() external view returns(DataTypes.Project[] memory){
    DataTypes.Project[] memory allProjects = new DataTypes.Project[](projectCounter -1);
    for(uint256 i=1; i<projectCounter; i++){
        allProjects[i-1]= projects[i];
    }
    return allProjects; 
}
// investment functions
function invest(uint256 _projectId) external whenNotPaused payable projectExists(_projectId){
 DataTypes.Project storage project= projects[_projectId];
 require(project.status== DataTypes.ProjectStatus.Active, "Project not active");
 require(block.timestamp<= project.subscriptionEnd, "Subscription ended");
 require(msg.value >= project.minInvestment, "Below minimum investment");
 require(msg.value <= project.maxInvestment, "Above maximum investment");
 require(project.currentSupply < project.supplyCap, "Supply can reached");

 (bool sent, ) = project.treasuryWallet.call{value: msg.value}(" ");

 require(sent , "Transfer failed");

 uint256 investmentId= investmentCounter++;
 investments[investmentId]= DataTypes.Investment({
    id: investmentId,
    projectId: _projectId,
    investor: msg.sender,
    amount : msg.value,
    tokenAmount: 0,
    status: DataTypes.InvestmentStatus.Pending,
    createdAt: block.timestamp,
    updatedAt:0
});
userInvestments[msg.sender].push(investmentId);
projectInvestments[_projectId].push(investmentId);

emit Events.InvestmentCreated(investmentId, _projectId, msg.sender, msg.value, block.timestamp);

}

function investmentWithUSDC(uint256 _projectId, uint256 _amount) external whenNotPaused projectExists(_projectId){
    DataTypes.Project storage project= projects[_projectId];

    require(project.status == DataTypes.ProjectStatus.Active," Project not active ");
    require(block.timestamp <=project.subscriptionEnd, "Subscription end");
    require(_amount>=project.minInvestment, "Above maximum investment");
    require(_amount <= project.maxInvestment, "Above maximum investment");
    require(project.currentSupply< project.supplyCap, "Supply cap reached");

    IERC20(usdcAddress).safeTransferFrom(msg.sender, project.treasuryWallet, _amount);
    uint256 investmentId= investmentCounter++;
    investments[investmentId]= DataTypes.Investment({
        id:investmentId,
        projectId: _projectId,
        investor: msg.sender,
        amount:_amount,
        tokenAmount:0,
        status: DataTypes.InvestmentStatus.Pending,
        createdAt: block.timestamp,
        updatedAt:0
    });
    userInvestments[msg.sender].push(investmentId);
    projectInvestments[_projectId].push(investmentId);
    emit Events.InvestmentCreated(investmentId, _projectId, msg.sender, _amount, block.timestamp);
}
function settleInvestment(uint256 _investmentId) external onlyAdmin{
    DataTypes.Investment storage investment= investments[_investmentId];
    require(investment.id != 0 , "Investment not found");
    require(investment.status== DataTypes.InvestmentStatus.Pending, "Already settled");

    DataTypes.Project storage project= projects[investment.projectId];
    uint256 tokenAmount = investment.amount;

    require(project.currentSupply + tokenAmount <= project.supplyCap, "supply cap reached");

    RestrictedToken token = RestrictedToken(project.tokenAddress);
    token.mint(investment.investor, tokenAmount);

    investment.tokenAmount= tokenAmount;
    investment.status= DataTypes.InvestmentStatus.Settled;
    investment.updatedAt= block.timestamp;

    project.currentSupply +=tokenAmount;
}

// token verification

function verifyWalletForProject(uint256 _projectId, address _wallet, bool _status) external onlyAdmin projectExists(_projectId){
    DataTypes.Project memory project= projects[_projectId];
    RestrictedToken token= RestrictedToken(project.tokenAddress);
    token.verifyWallet(_wallet, _status);

}

function verifyMulttipleWalletsForProject(uint256 _projectId, address[] calldata wallets, bool _status)  external onlyAdmin projectExists(_projectId){
 DataTypes.Project memory project= projects[_projectId];
 RestrictedToken token= RestrictedToken(project.tokenAddress);
 token.verifiMultipleWallets(wallets, _status);
}

//distribution function
function createDistribution(uint256 _projectId, uint256 _totalProfit, address _payableAsset, uint256 _recordDate ) external onlyAdmin projectExists(_projectId){
    DataTypes.Project memory project= projects[_projectId];
    require(_totalProfit>0, "No profit");
    require(project.currentSupply>0, "No supply");

    uint256 distributionId= distributionCounter++;
    distributions[distributionId]= DataTypes.Distribution({
        id: distributionId,
        projectId:_projectId,
        totalProfit:_totalProfit,
         payableAsset:  _payableAsset,   
        recordDate: block.timestamp,
        totalSupplyAtRecord:project.currentSupply,
        status: DataTypes.DistributionStatus.Created,
        createdBy:msg.sender,
        executedAt: 0
    });
 emit Events.DistributionCreated(distributionId, _projectId, _totalProfit, block.timestamp);
}


function distributeToInvestor(uint256 _distributionId, address _investor, uint256 tokenHolding) public onlyAdmin{
    DataTypes.Distribution storage distribution= distributions[_distributionId];
    require(distribution.id != 0, "Distribution not found");
    require(distribution.status== DataTypes.DistributionStatus.Created,"Already executed");
    require(distribution.totalSupplyAtRecord>0, "Zero supply");

    if(payouts[_distributionId][_investor].isPaid)return;
    uint256 entitlement= (tokenHolding * distribution.totalProfit)/ distribution.totalSupplyAtRecord;
    if(entitlement== 0) return;

  address treasuryWallet = projects[distribution.projectId].treasuryWallet;
    
    // Transfer tokens
    IERC20(usdcAddress).safeTransferFrom(treasuryWallet, _investor, entitlement);
    payouts[_distributionId][_investor]= DataTypes.Payout({
        payoutId:_distributionId,
        epochId: _distributionId,
        investor:_investor,
        tokenHolding: tokenHolding,
        entitlement:  entitlement,
        isPaid: true,
        paidAt:block.timestamp
    });
emit Events.DistributionExecuted(_distributionId, _investor, entitlement, block.timestamp);
}

function distributeToAllInvestors(uint256 _distributionId, address[] calldata _investors, uint256[] calldata tokenHoldings) external onlyAdmin{
   require(_investors.length == tokenHoldings.length, "Array length mismatch");
    
    // Batch process to save gas
    for (uint256 i = 0; i < _investors.length; i++) {
      distributeToInvestor (_distributionId, _investors[i], tokenHoldings[i]);
    }
}
 function finalizeDistribution(uint256 _distributionId) external onlyAdmin {
        DataTypes.Distribution storage distribution = distributions[_distributionId];
        require(distribution.id != 0, "Distribution not found");
        require(distribution.status == DataTypes.DistributionStatus.Created, "Already executed");
        distribution.status = DataTypes.DistributionStatus.Executed;
        distribution.executedAt = block.timestamp;
    }

    //view function

function getUserInvestments(address _user) external view returns (DataTypes.Investment[] memory) {
        uint256[] memory userInvIds = userInvestments[_user];
        DataTypes.Investment[] memory result = new DataTypes.Investment[](userInvIds.length);
        for (uint256 i = 0; i < userInvIds.length; i++) {
            result[i] = investments[userInvIds[i]];
        }
        return result;
    }
   
function getUserPortfolio(address _user) external view returns (
        uint256 totalInvested,
        uint256 totalTokens,
        uint256 activeCount
    ) {
        uint256[] memory userInvIds = userInvestments[_user];
        for (uint256 i = 0; i < userInvIds.length; i++) {
            DataTypes.Investment memory inv = investments[userInvIds[i]];
            if (inv.status == DataTypes.InvestmentStatus.Settled) {
                totalInvested += inv.amount;
                totalTokens += inv.tokenAmount;
                activeCount++;
            }
        }
        return (totalInvested, totalTokens, activeCount);
    }

function getUserTokenBalance(address _user, uint256 _projectId) external view projectExists(_projectId) returns (uint256) {
        DataTypes.Project memory project = projects[_projectId];
        RestrictedToken token = RestrictedToken(project.tokenAddress);
        return token.balanceOf(_user);
    }
function getProjectInvestments(uint256 _projectId) external view projectExists(_projectId) returns (DataTypes.Investment[] memory) {
        uint256[] memory projInvIds = projectInvestments[_projectId];
        DataTypes.Investment[] memory result = new DataTypes.Investment[](projInvIds.length);
        for (uint256 i = 0; i < projInvIds.length; i++) {
            result[i] = investments[projInvIds[i]];
        }
        return result;
    }

    //settings
function setUsdcAddress(address _newUsdc) external onlyOwner {
        usdcAddress = _newUsdc;
    }
    //emergency withdraw 
function toggleGlobalPause() external onlyOwner {
        globalPaused = !globalPaused;
        if (globalPaused) {
            _pause();
        } else {
            _unpause();
        }
        emit Events.GlobalPauseToggled(globalPaused,msg.sender, block.timestamp);
    }
    // Multi-Sig Emergency Withdraw 
function emergencyWithdrawMultiSig(address _token, address _to, uint256 _amount) external {
        require(msg.sender == address(this), "Only via multi-sig");
        IERC20(_token).safeTransfer(_to, _amount);
        emit Events.EmergencyWithdraw(_token, _to, _amount,msg.sender, block.timestamp);
    }
function proposeEmergencyWithdraw(address _token, address _to, uint256 _amount) external onlyMultiSigOwner returns (bytes32) {
        bytes memory data = abi.encodeWithSignature("emergencyWithdrawMultiSig(address,address,uint256)", _token, _to, _amount);
        return proposeTransaction(address(this), data, 0);
    }

function proposeEmergencyWithdrawETH(address payable _to, uint256 _amount) external onlyMultiSigOwner returns (bytes32) {
        bytes memory data = abi.encodeWithSignature("emergencyWithdrawETHMultiSig(address,uint256)", _to, _amount);
        return proposeTransaction(address(this), data, 0);
    }
function emergencyWithdrawETHMultiSig(address payable _to, uint256 _amount) external {
        require(msg.sender == address(this), "Only via multi-sig");
        (bool sent, ) = _to.call{value: _amount}("");
        require(sent, "ETH withdraw failed");
        emit Events.EmergencyWithdraw(address(0), _to, _amount,msg.sender, block.timestamp);
    }    
 // Direct Emergency Withdraw only owner
    function emergencyWithdrawDirect(address _token, address _to, uint256 _amount) external onlyOwner {
        IERC20(_token).safeTransfer(_to, _amount);
        emit Events.EmergencyWithdraw(_token, _to, _amount,msg.sender, block.timestamp);
    }
    
    function emergencyWithdrawETHDirect(address payable _to, uint256 _amount) external onlyOwner {
        (bool sent, ) = _to.call{value: _amount}("");
        require(sent, "ETH withdraw failed");
        emit Events.EmergencyWithdraw(address(0), _to, _amount, msg.sender, block.timestamp);
    }
     receive() external payable {}
    
    function getContractBalance() external view returns (uint256) {
        return address(this).balance;
    }
}



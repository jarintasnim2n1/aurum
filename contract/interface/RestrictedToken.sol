// SPDX-License-Identifier: MIT
pragma solidity ^0.8.19;

import "@openzeppelin/contracts/token/ERC20/ERC20.sol";

// @ a controlled token distribution
// owner can mint new token , verify wallet before transfer, change setting
//user can send approve token

contract RestrictedToken is ERC20 {
   address public owner;
   mapping(address=>bool) public isVerified;
   mapping (address=>mapping(address=>uint256))private allowances;
   bool public transferRestrictionEnable =true;
   address public coreContract;
   event WalletVerified(address indexed  wallet, bool status);
    modifier onlyOwner(){
        require(msg.sender==owner, "only owner");
        _;
    }

    constructor(string memory _name,string memory _symbol) ERC20( _name, _symbol){
        owner= msg.sender;
        isVerified[msg.sender]=true;
    }

   function transfer(address to, uint256 amount) public override returns(bool){
    if(transferRestrictionEnable){
        require(isVerified[to]|| to == address(0), "Receipient not verified");
    }
    return super.transfer(to,amount);
   }
    function transferFrom(address from , address to, uint256 amount) public override returns(bool){
         if(transferRestrictionEnable){
        require(isVerified[to]|| to == address(0), "Receipient not verified");
    }
    return super.transferFrom(from, to, amount);
    }

    function approve(address spender, uint256 amount) public override returns(bool){
        return super.approve(spender,amount);
    }

    function verifyWallet(address _wallet, bool _status) external onlyOwner{
        isVerified[_wallet]=_status;
        emit WalletVerified(_wallet, _status);
    }

    function verifiMultipleWallets(address[] calldata _wallets, bool _status) external onlyOwner{
        for(uint256 i=0; i<_wallets.length; i++){
            isVerified[_wallets[i]]=_status;
            emit WalletVerified(_wallets[i], _status);
        }
    }

    function mint(address _to, uint256 _amount) external onlyOwner{
        require(isVerified[_to], "Wallet not verified");
        _mint(_to, _amount);
    }

    function setCoreContract(address _newContract) external onlyOwner{
        coreContract= _newContract;
    }
    function toggleTransferRestriction() external onlyOwner{
        transferRestrictionEnable =!transferRestrictionEnable;
    }

    //view function
    function name() public view override returns (string memory){
        return super.name();
    }
     function symbol() public view override returns (string memory) {
        return super.symbol();
    }

    function decimals() public view override returns (uint8) {
        return super.decimals();
    }

    function totalSupply() public view override returns (uint256) {
        return super.totalSupply();
    }

    function balanceOf(address account) public view override returns (uint256) {
        return super.balanceOf(account);
    }

    function allowance(address owner_, address spender) public view override returns (uint256) {
        return super.allowance(owner_, spender);
    }
}
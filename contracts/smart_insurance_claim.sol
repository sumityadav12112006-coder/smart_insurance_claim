// SPDX-License-Identifier: MIT
pragma solidity ^0.8.0;

/**
 * @title Smart Insurance Claim Processing
 * @dev Automated insurance claim submission, verification, and payment processing
 */
contract Project {
    
    // Enums
    enum ClaimStatus { Pending, Approved, Rejected, Paid }
    enum PolicyType { Health, Auto, Property, Life }
    
    // Structs
    struct Policy {
        uint256 policyId;
        address policyholder;
        PolicyType policyType;
        uint256 coverageAmount;
        uint256 premium;
        uint256 expiryDate;
        bool isActive;
    }
    
    struct Claim {
        uint256 claimId;
        uint256 policyId;
        address claimant;
        uint256 claimAmount;
        string description;
        uint256 submissionDate;
        ClaimStatus status;
        string rejectionReason;
    }
    
    // State variables
    address public admin;
    uint256 public policyCounter;
    uint256 public claimCounter;
    uint256 public totalFunds;
    
    mapping(uint256 => Policy) public policies;
    mapping(uint256 => Claim) public claims;
    mapping(address => uint256[]) public userPolicies;
    mapping(address => uint256[]) public userClaims;
    
    // Events
    event PolicyCreated(uint256 indexed policyId, address indexed policyholder, PolicyType policyType, uint256 coverageAmount);
    event ClaimSubmitted(uint256 indexed claimId, uint256 indexed policyId, address indexed claimant, uint256 claimAmount);
    event ClaimProcessed(uint256 indexed claimId, ClaimStatus status, string reason);
    event ClaimPaid(uint256 indexed claimId, address indexed claimant, uint256 amount);
    event FundsDeposited(address indexed depositor, uint256 amount);
    
    // Modifiers
    modifier onlyAdmin() {
        require(msg.sender == admin, "Only admin can perform this action");
        _;
    }
    
    modifier policyExists(uint256 _policyId) {
        require(_policyId > 0 && _policyId <= policyCounter, "Policy does not exist");
        _;
    }
    
    modifier claimExists(uint256 _claimId) {
        require(_claimId > 0 && _claimId <= claimCounter, "Claim does not exist");
        _;
    }
    
    constructor() {
        admin = msg.sender;
    }
    
    /**
     * @dev Core Function 1: Submit Insurance Claim
     * @param _policyId ID of the policy for which claim is being submitted
     * @param _claimAmount Amount being claimed
     * @param _description Description of the claim incident
     */
    function submitClaim(
        uint256 _policyId,
        uint256 _claimAmount,
        string memory _description
    ) public policyExists(_policyId) returns (uint256) {
        Policy storage policy = policies[_policyId];
        
        require(policy.isActive, "Policy is not active");
        require(policy.policyholder == msg.sender, "Only policyholder can submit claim");
        require(block.timestamp < policy.expiryDate, "Policy has expired");
        require(_claimAmount > 0, "Claim amount must be greater than zero");
        require(_claimAmount <= policy.coverageAmount, "Claim amount exceeds coverage");
        
        claimCounter++;
        
        claims[claimCounter] = Claim({
            claimId: claimCounter,
            policyId: _policyId,
            claimant: msg.sender,
            claimAmount: _claimAmount,
            description: _description,
            submissionDate: block.timestamp,
            status: ClaimStatus.Pending,
            rejectionReason: ""
        });
        
        userClaims[msg.sender].push(claimCounter);
        
        emit ClaimSubmitted(claimCounter, _policyId, msg.sender, _claimAmount);
        
        return claimCounter;
    }
    
    /**
     * @dev Core Function 2: Process Claim (Approve/Reject)
     * @param _claimId ID of the claim to process
     * @param _approve True to approve, false to reject
     * @param _reason Reason for rejection (empty if approved)
     */
    function processClaim(
        uint256 _claimId,
        bool _approve,
        string memory _reason
    ) public onlyAdmin claimExists(_claimId) {
        Claim storage claim = claims[_claimId];
        
        require(claim.status == ClaimStatus.Pending, "Claim already processed");
        
        if (_approve) {
            require(totalFunds >= claim.claimAmount, "Insufficient funds to approve claim");
            claim.status = ClaimStatus.Approved;
            emit ClaimProcessed(_claimId, ClaimStatus.Approved, "Claim approved");
        } else {
            require(bytes(_reason).length > 0, "Rejection reason required");
            claim.status = ClaimStatus.Rejected;
            claim.rejectionReason = _reason;
            emit ClaimProcessed(_claimId, ClaimStatus.Rejected, _reason);
        }
    }
    
    /**
     * @dev Core Function 3: Pay Approved Claim
     * @param _claimId ID of the approved claim to pay
     */
    function payClaim(uint256 _claimId) public onlyAdmin claimExists(_claimId) {
        Claim storage claim = claims[_claimId];
        
        require(claim.status == ClaimStatus.Approved, "Claim must be approved first");
        require(totalFunds >= claim.claimAmount, "Insufficient contract funds");
        
        claim.status = ClaimStatus.Paid;
        totalFunds -= claim.claimAmount;
        
        payable(claim.claimant).transfer(claim.claimAmount);
        
        emit ClaimPaid(_claimId, claim.claimant, claim.claimAmount);
    }
    
    // Additional helper functions
    
    /**
     * @dev Create a new insurance policy
     */
    function createPolicy(
        address _policyholder,
        PolicyType _policyType,
        uint256 _coverageAmount,
        uint256 _premium,
        uint256 _durationInDays
    ) public onlyAdmin returns (uint256) {
        require(_policyholder != address(0), "Invalid policyholder address");
        require(_coverageAmount > 0, "Coverage amount must be greater than zero");
        
        policyCounter++;
        
        policies[policyCounter] = Policy({
            policyId: policyCounter,
            policyholder: _policyholder,
            policyType: _policyType,
            coverageAmount: _coverageAmount,
            premium: _premium,
            expiryDate: block.timestamp + (_durationInDays * 1 days),
            isActive: true
        });
        
        userPolicies[_policyholder].push(policyCounter);
        
        emit PolicyCreated(policyCounter, _policyholder, _policyType, _coverageAmount);
        
        return policyCounter;
    }
    
    /**
     * @dev Deposit funds into contract for claim payments
     */
    function depositFunds() public payable onlyAdmin {
        require(msg.value > 0, "Must deposit positive amount");
        totalFunds += msg.value;
        emit FundsDeposited(msg.sender, msg.value);
    }
    
    /**
     * @dev Get user's policies
     */
    function getUserPolicies(address _user) public view returns (uint256[] memory) {
        return userPolicies[_user];
    }
    
    /**
     * @dev Get user's claims
     */
    function getUserClaims(address _user) public view returns (uint256[] memory) {
        return userClaims[_user];
    }
    
    /**
     * @dev Get claim details
     */
    function getClaimDetails(uint256 _claimId) public view claimExists(_claimId) returns (
        uint256 policyId,
        address claimant,
        uint256 claimAmount,
        string memory description,
        ClaimStatus status,
        string memory rejectionReason
    ) {
        Claim memory claim = claims[_claimId];
        return (
            claim.policyId,
            claim.claimant,
            claim.claimAmount,
            claim.description,
            claim.status,
            claim.rejectionReason
        );
    }
    
    /**
     * @dev Get contract balance
     */
    function getContractBalance() public view returns (uint256) {
        return address(this).balance;
    }
}

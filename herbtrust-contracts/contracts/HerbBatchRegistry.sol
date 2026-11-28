
 // SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "@openzeppelin/contracts/access/AccessControl.sol";

contract HerbBatchRegistry is AccessControl {
    error BatchExists(bytes32 batchId);
    error BatchNotFound(bytes32 batchId);
    error InvalidInput();

    bytes32 public constant LAB_ROLE = keccak256("LAB_ROLE");
    bytes32 public constant MANUFACTURER_ROLE = keccak256("MANUFACTURER_ROLE");

    struct Batch {
        address creator;
        address custodian;
        string species;
        uint256 quantityGrams;
        bytes32 metadataHash;
        uint64 createdAt;
        bool exists;
        bool labVerified;
        uint256 eventCount;
    }

    mapping(bytes32 => Batch) private batches;

    event BatchRegistered(
        bytes32 indexed batchId,
        address indexed creator,
        string species,
        uint256 quantityGrams,
        bytes32 metadataHash,
        uint64 timestamp
    );

    event Handoff(
        bytes32 indexed batchId,
        address indexed from,
        address indexed to,
        bytes32 noteHash,
        uint64 timestamp
    );

    event LabVerified(
        bytes32 indexed batchId,
        address indexed lab,
        bytes32 certHash,
        uint64 timestamp
    );

    event Processed(
        bytes32 indexed batchId,
        address indexed manufacturer,
        bytes32 eventHash,
        uint64 timestamp
    );

    constructor() {
        _grantRole(DEFAULT_ADMIN_ROLE, msg.sender);
    }

    function registerBatch(
        bytes32 batchId,
        string calldata species,
        uint256 quantityGrams,
        bytes32 metadataHash
    ) external {
        if (
            batchId == bytes32(0) ||
            bytes(species).length == 0 ||
            quantityGrams == 0 ||
            metadataHash == bytes32(0)
        ) revert InvalidInput();

        if (batches[batchId].exists) revert BatchExists(batchId);

        uint64 timestamp = uint64(block.timestamp);

        batches[batchId] = Batch({
            creator: msg.sender,
            custodian: msg.sender,
            species: species,
            quantityGrams: quantityGrams,
            metadataHash: metadataHash,
            createdAt: timestamp,
            exists: true,
            labVerified: false,
            eventCount: 1
        });

        emit BatchRegistered(
            batchId,
            msg.sender,
            species,
            quantityGrams,
            metadataHash,
            timestamp
        );
    }

    function recordHandoff(
        bytes32 batchId,
        address to,
        bytes32 noteHash
    ) external {
        Batch storage batch = batches[batchId];

        if (!batch.exists) revert BatchNotFound(batchId);
        if (msg.sender != batch.custodian) revert InvalidInput();
        if (to == address(0) || noteHash == bytes32(0)) revert InvalidInput();

        address previousCustodian = batch.custodian;
        batch.custodian = to;
        batch.eventCount++;

        emit Handoff(
            batchId,
            previousCustodian,
            to,
            noteHash,
            uint64(block.timestamp)
        );
    }

    function recordLabVerification(
        bytes32 batchId,
        bytes32 certHash
    ) external onlyRole(LAB_ROLE) {
        Batch storage batch = batches[batchId];

        if (!batch.exists) revert BatchNotFound(batchId);
        if (certHash == bytes32(0)) revert InvalidInput();

        batch.labVerified = true;
        batch.eventCount++;

        emit LabVerified(
            batchId,
            msg.sender,
            certHash,
            uint64(block.timestamp)
        );
    }

    function recordProcessing(
        bytes32 batchId,
        bytes32 eventHash
    ) external onlyRole(MANUFACTURER_ROLE) {
        Batch storage batch = batches[batchId];

        if (!batch.exists) revert BatchNotFound(batchId);
        if (eventHash == bytes32(0)) revert InvalidInput();

        batch.eventCount++;

        emit Processed(
            batchId,
            msg.sender,
            eventHash,
            uint64(block.timestamp)
        );
    }

    function getBatch(bytes32 batchId)
        external
        view
        returns (
            address creator,
            address custodian,
            string memory species,
            uint256 quantityGrams,
            bytes32 metadataHash,
            uint64 createdAt,
            bool exists
        )
    {
        Batch storage batch = batches[batchId];

        if (!batch.exists) revert BatchNotFound(batchId);

        return (
            batch.creator,
            batch.custodian,
            batch.species,
            batch.quantityGrams,
            batch.metadataHash,
            batch.createdAt,
            batch.exists
        );
    }

    function verifyBatch(bytes32 batchId)
        external
        view
        returns (bool exists, bool labVerified, uint256 eventCount)
    {
        Batch storage batch = batches[batchId];

        return (
            batch.exists,
            batch.labVerified,
            batch.eventCount
        );
    }
}

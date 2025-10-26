pragma solidity ^0.8.30;

contract LiskGarden {
    enum GrowthStage {
        SEED,
        SPROUT,
        GROWING,
        BLOOMING
    }

    struct Plant {
        uint256 id;
        address owner;
        GrowthStage stage;
        uint256 plantedDate;
        uint256 lastWatered;
        uint256 waterLevel;
        bool exists;
        bool isDead;
    }

    uint256 public constant PLANT_PRICE = 0.001 ether;
    uint256 public constant PLANT_REWARD = 0.003 ether;
    uint256 public constant STAGE_DURATION = 60 seconds;
    uint256 public constant DEPLETION_DURATIOn = 30 seconds;
    uint8 public constant DEPLETION_RATE = 2;

    mapping(uint256 => Plant) public plants;
    mapping(address => uint256[]) public userPlants;

    uint256 public plantCounter;
    address public owner;

    event PlantSeeded (address indexed owner, uint256 indexed plantId);
    event PlantWatered (uint256 indexed plantId, uint256 indexed newWaterLevel);
    event PlantHarvested (uint256 indexed plantId, address indexed owner, uint256 indexed reward);
    event StageAdvanced (uint256 indexed plantId, GrowthStage newStage);
    event PlantDied (uint256 indexed plantId);

    constructor () {
        owner = msg.sender;
    }

    // plant seed pay O,001 ETH
    function plantSeed () external payable returns (uint256) {
        require(msg.value >= PLANT_PRICE, "Need a minimum of 0.001 ETH");

        plantCounter++;
        Plant memory newPlant = Plant({
            id : plantCounter,
            owner : msg.sender,
            stage : GrowthStage.SEED,
            plantedDate : block.timestamp,
            lastWatered : block.timestamp,
            waterLevel : 100,
            exists : true,
            isDead : false
        });
        plants[plantCounter] = newPlant;
        userPlants[msg.sender].push(plantCounter);
        emit PlantSeeded(newPlant.owner, newPlant.id);
        return newPlant.id;
    }

    function calculateWaterLevel (uint256 plantId) public view returns (uint256) {
        Plant memory plant = plants[plantId];

        if (!plant.exists || plant.isDead){
            return 0;
        }

        uint256 timeSinceWatered = block.timestamp - plant.lastWatered;
        uint256 depletionInterval = timeSinceWatered / DEPLETION_DURATIOn;
        uint256 waterLost = depletionInterval *  DEPLETION_RATE;
        
        if (waterLost >= plant.waterLevel){
            return 0;
        }

        return plant.waterLevel - waterLost;
    }

    function updateWaterLevel (uint256 plantId) internal {
        Plant memory plant = plants[plantId];
        uint256 currWater = calculateWaterLevel(plantId);
        plant.waterLevel = currWater;
        if (currWater == 0 && !plant.isDead){
            plant.isDead = true;
            emit PlantDied(plantId);
        }
    }

    function waterPlant (uint256 plantId) external {
        Plant memory plant = plants[plantId];
        require(plant.exists, "Plant does not exist");
        require(plant.owner == msg.sender, "Not owner");
        require(plant.isDead == false, "Plant is dead");

        plant.waterLevel = 100;
        plant.lastWatered = block.timestamp;
        emit PlantWatered(plantId, plant.waterLevel);
        updatePlantStage(plantId);
    }


    function updatePlantStage (uint256 plantId) public {
        Plant memory plant = plants[plantId];
        require(plant.exists, "Plant does not exist");
        updateWaterLevel(plantId);
        if (plant.isDead){
            return;
        }
        uint256 timeSincePlanted = block.timestamp - plant.plantedDate;
        GrowthStage oldStage = plant.stage;
        if (oldStage == GrowthStage.SEED && timeSincePlanted >= STAGE_DURATION){
           plant.stage = GrowthStage.SPROUT;
           emit StageAdvanced(plantId, plant.stage);
        }
        else if (oldStage == GrowthStage.SPROUT && timeSincePlanted >= 2 * STAGE_DURATION){
            plant.stage = GrowthStage.GROWING;
            emit StageAdvanced(plantId, plant.stage);
        }
        else if (oldStage == GrowthStage.GROWING && timeSincePlanted >= 3 * STAGE_DURATION){
            plant.stage = GrowthStage.BLOOMING;
            emit StageAdvanced(plantId, plant.stage);
        }
    }

    function harvestPlant (uint256 plantId) external {
        Plant memory plant = plants[plantId]; 
        require(plant.exists, "Plant does not exist");
        require(plant.owner == msg.sender, "Not owner");
        require(plant.isDead, "Plant is dead");

        updatePlantStage(plantId);

        require(plant.stage == GrowthStage.BLOOMING);
        plant.exists = false;

        emit PlantHarvested(plantId, owner, PLANT_REWARD);

        (bool success, ) = plant.owner.call{value: 0.001 ether}("");
        require(success, "Transfer failed");
    }

    function getPlant(uint256 plantId) external view returns (Plant memory) {
        Plant memory plant = plants[plantId];
        plant.waterLevel = calculateWaterLevel(plantId);
        return plant;
    }

    function getUserPlants(address user) external view returns (uint256[] memory) {
        return userPlants[user];
    }

    function withdraw() external {
        require(msg.sender == owner, "Bukan owner");
        (bool success, ) = owner.call{value: address(this).balance}("");
        require(success, "Transfer gagal");
    }

    receive() external payable {}    
}
package main

import (
    "log"
    "github.com/hyperledger/fabric-contract-api-go/contractapi"
    "github.com/rgl/defense-trade-cc/src/contracts"
)

func main() {
    cc, err := contractapi.NewChaincode(&contracts.DefenseTradeContract{})
    if err != nil {
        log.Fatalf("chaincode create failed: %v", err)
    }
    if err := cc.Start(); err != nil {
        log.Fatalf("chaincode start failed: %v", err)
    }
}

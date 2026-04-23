// package contracts

// import (
//     "encoding/json"
//     "fmt"
//     "time"

//     "github.com/hyperledger/fabric-contract-api-go/contractapi"
//     "github.com/rgl/defense-trade-cc/src/models"
// )

// // DefenseTradeContract — main chaincode
// type DefenseTradeContract struct {
//     contractapi.Contract
// }

// // ─────────────────────────────────────────────────────────────
// // WEAPON FUNCTIONS — RGL karta hai
// // ─────────────────────────────────────────────────────────────

// // ListWeapon — RGL naya weapon add karta hai
// func (c *DefenseTradeContract) ListWeapon(
//     ctx contractapi.TransactionContextInterface,
//     id, name, description string,
//     price float64,
//     quantity int,
// ) (*models.Weapon, error) {

//     // Sirf RGL list kar sakta hai
//     msp, err := ctx.GetClientIdentity().GetMSPID()
//     if err != nil {
//         return nil, fmt.Errorf("MSP ID error: %v", err)
//     }
//     if msp != "RGLMSP" {
//         return nil, fmt.Errorf("only RGL can list weapons, got: %s", msp)
//     }

//     // Already exist?
//     existing, _ := ctx.GetStub().GetState("WEAPON_" + id)
//     if existing != nil {
//         return nil, fmt.Errorf("weapon %s already exists", id)
//     }

//     weapon := models.Weapon{
//         ID:          id,
//         Name:        name,
//         Description: description,
//         Price:       price,
//         Quantity:    quantity,
//         Status:      "available",
//         ListedBy:    msp,
//         CreatedAt:   time.Now().UTC().Format(time.RFC3339),
//     }

//     weaponJSON, _ := json.Marshal(weapon)
//     err = ctx.GetStub().PutState("WEAPON_"+id, weaponJSON)
//     if err != nil {
//         return nil, fmt.Errorf("failed to save weapon: %v", err)
//     }

//     return &weapon, nil
// }

// // GetWeapon — Ek weapon ki details lo
// func (c *DefenseTradeContract) GetWeapon(
//     ctx contractapi.TransactionContextInterface,
//     id string,
// ) (*models.Weapon, error) {

//     data, err := ctx.GetStub().GetState("WEAPON_" + id)
//     if err != nil {
//         return nil, fmt.Errorf("failed to read weapon: %v", err)
//     }
//     if data == nil {
//         return nil, fmt.Errorf("weapon %s not found", id)
//     }

//     var weapon models.Weapon
//     json.Unmarshal(data, &weapon)
//     return &weapon, nil
// }

// // GetAllWeapons — Sab weapons list karo
// func (c *DefenseTradeContract) GetAllWeapons(
//     ctx contractapi.TransactionContextInterface,
// ) ([]*models.Weapon, error) {

//     // Range query — WEAPON_ prefix wale sab
//     iterator, err := ctx.GetStub().GetStateByRange("WEAPON_", "WEAPON_~")
//     if err != nil {
//         return nil, fmt.Errorf("query failed: %v", err)
//     }
//     defer iterator.Close()

//     var weapons []*models.Weapon
//     for iterator.HasNext() {
//         result, err := iterator.Next()
//         if err != nil {
//             continue
//         }
//         var weapon models.Weapon
//         json.Unmarshal(result.Value, &weapon)
//         weapons = append(weapons, &weapon)
//     }

//     return weapons, nil
// }

// // ─────────────────────────────────────────────────────────────
// // ORDER FUNCTIONS — Buyer karta hai
// // ─────────────────────────────────────────────────────────────

// // BuyWeapon — Buyer weapon kharidta hai
// func (c *DefenseTradeContract) BuyWeapon(
//     ctx contractapi.TransactionContextInterface,
//     orderId, weaponId string,
//     quantity int,
// ) (*models.Order, error) {

//     // Buyer MSP ID lo
//     buyerMsp, err := ctx.GetClientIdentity().GetMSPID()
//     if err != nil {
//         return nil, fmt.Errorf("MSP ID error: %v", err)
//     }

//     // RGL buy nahi kar sakta
//     if buyerMsp == "RGLMSP" {
//         return nil, fmt.Errorf("RGL cannot buy weapons")
//     }

//     // Weapon exist karta hai?
//     weaponData, err := ctx.GetStub().GetState("WEAPON_" + weaponId)
//     if err != nil || weaponData == nil {
//         return nil, fmt.Errorf("weapon %s not found", weaponId)
//     }

//     var weapon models.Weapon
//     json.Unmarshal(weaponData, &weapon)

//     // Available hai?
//     if weapon.Status != "available" {
//         return nil, fmt.Errorf("weapon %s is not available", weaponId)
//     }

//     // Quantity check
//     if weapon.Quantity < quantity {
//         return nil, fmt.Errorf("insufficient quantity: available %d, requested %d",
//             weapon.Quantity, quantity)
//     }

//     // Order already exist?
//     existing, _ := ctx.GetStub().GetState("ORDER_" + orderId)
//     if existing != nil {
//         return nil, fmt.Errorf("order %s already exists", orderId)
//     }

//     now := time.Now().UTC().Format(time.RFC3339)

//     // Order banao
//     order := models.Order{
//         ID:         orderId,
//         WeaponID:   weaponId,
//         WeaponName: weapon.Name,
//         BuyerID:    buyerMsp,
//         BuyerMSP:   buyerMsp,
//         Quantity:   quantity,
//         TotalPrice: weapon.Price * float64(quantity),
//         Status:     "pending",
//         CreatedAt:  now,
//         UpdatedAt:  now,
//     }

//     // Weapon quantity update karo
//     weapon.Quantity -= quantity
//     if weapon.Quantity == 0 {
//         weapon.Status = "sold"
//     }

//     // Save dono
//     orderJSON, _ := json.Marshal(order)
//     weaponJSON, _ := json.Marshal(weapon)

//     ctx.GetStub().PutState("ORDER_"+orderId, orderJSON)
//     ctx.GetStub().PutState("WEAPON_"+weaponId, weaponJSON)

//     return &order, nil
// }

// // GetOrder — Order details lo
// func (c *DefenseTradeContract) GetOrder(
//     ctx contractapi.TransactionContextInterface,
//     orderId string,
// ) (*models.Order, error) {

//     data, err := ctx.GetStub().GetState("ORDER_" + orderId)
//     if err != nil || data == nil {
//         return nil, fmt.Errorf("order %s not found", orderId)
//     }

//     var order models.Order
//     json.Unmarshal(data, &order)
//     return &order, nil
// }

// // GetAllOrders — Sab orders lo
// func (c *DefenseTradeContract) GetAllOrders(
//     ctx contractapi.TransactionContextInterface,
// ) ([]*models.Order, error) {

//     iterator, err := ctx.GetStub().GetStateByRange("ORDER_", "ORDER_~")
//     if err != nil {
//         return nil, fmt.Errorf("query failed: %v", err)
//     }
//     defer iterator.Close()

//     var orders []*models.Order
//     for iterator.HasNext() {
//         result, err := iterator.Next()
//         if err != nil {
//             continue
//         }
//         var order models.Order
//         json.Unmarshal(result.Value, &order)
//         orders = append(orders, &order)
//     }

//     return orders, nil
// }

// // ApproveOrder — RGL order approve karta hai
// func (c *DefenseTradeContract) ApproveOrder(
//     ctx contractapi.TransactionContextInterface,
//     orderId string,
// ) (*models.Order, error) {

//     msp, _ := ctx.GetClientIdentity().GetMSPID()
//     if msp != "RGLMSP" {
//         return nil, fmt.Errorf("only RGL can approve orders")
//     }

//     data, err := ctx.GetStub().GetState("ORDER_" + orderId)
//     if err != nil || data == nil {
//         return nil, fmt.Errorf("order %s not found", orderId)
//     }

//     var order models.Order
//     json.Unmarshal(data, &order)

//     if order.Status != "pending" {
//         return nil, fmt.Errorf("order %s is already %s", orderId, order.Status)
//     }

//     order.Status    = "approved"
//     order.UpdatedAt = time.Now().UTC().Format(time.RFC3339)

//     orderJSON, _ := json.Marshal(order)
//     ctx.GetStub().PutState("ORDER_"+orderId, orderJSON)

//     return &order, nil
// }



package contracts

import (
	"crypto/sha256"
	"encoding/json"
	"fmt"
	"time"

	"github.com/hyperledger/fabric-contract-api-go/contractapi"
	"github.com/rgl/defense-trade-cc/src/models"
)

// DefenseTradeContract — main chaincode
type DefenseTradeContract struct {
	contractapi.Contract
}

// collectionName — buyer MSP se uski PDC collection naam nikalta hai
// RGL + Buyer1MSP → "RGLBuyer1MSPPrivateCollection"
// Ye naam add-org-to-channel.sh script ke saath match karta hai
func collectionName(buyerMSP string) string {
	return "RGL" + buyerMSP + "PrivateCollection"
}

// ─────────────────────────────────────────────────────────────
// WEAPON FUNCTIONS — public state, sab dekhein
// ─────────────────────────────────────────────────────────────

// ListWeapon — RGL naya weapon add karta hai
func (c *DefenseTradeContract) ListWeapon(
	ctx contractapi.TransactionContextInterface,
	id, name, description string,
	price float64,
	quantity int,
) (*models.Weapon, error) {

	msp, err := ctx.GetClientIdentity().GetMSPID()
	if err != nil {
		return nil, fmt.Errorf("MSP ID error: %v", err)
	}
	if msp != "RGLMSP" {
		return nil, fmt.Errorf("only RGL can list weapons, got: %s", msp)
	}

	existing, _ := ctx.GetStub().GetState("WEAPON_" + id)
	if existing != nil {
		return nil, fmt.Errorf("weapon %s already exists", id)
	}

	weapon := models.Weapon{
		ID:          id,
		Name:        name,
		Description: description,
		Price:       price,
		Quantity:    quantity,
		Status:      "available",
		ListedBy:    msp,
		CreatedAt:   time.Now().UTC().Format(time.RFC3339),
	}

	weaponJSON, _ := json.Marshal(weapon)
	if err := ctx.GetStub().PutState("WEAPON_"+id, weaponJSON); err != nil {
		return nil, fmt.Errorf("failed to save weapon: %v", err)
	}

	return &weapon, nil
}

// GetWeapon — public state se — sab dekh sakte hain
func (c *DefenseTradeContract) GetWeapon(
	ctx contractapi.TransactionContextInterface,
	id string,
) (*models.Weapon, error) {

	data, err := ctx.GetStub().GetState("WEAPON_" + id)
	if err != nil {
		return nil, fmt.Errorf("failed to read weapon: %v", err)
	}
	if data == nil {
		return nil, fmt.Errorf("weapon %s not found", id)
	}

	var weapon models.Weapon
	json.Unmarshal(data, &weapon)
	return &weapon, nil
}

// GetAllWeapons — public state — sab dekhein
func (c *DefenseTradeContract) GetAllWeapons(
	ctx contractapi.TransactionContextInterface,
) ([]*models.Weapon, error) {

	iterator, err := ctx.GetStub().GetStateByRange("WEAPON_", "WEAPON_~")
	if err != nil {
		return nil, fmt.Errorf("query failed: %v", err)
	}
	defer iterator.Close()

	var weapons []*models.Weapon
	for iterator.HasNext() {
		result, err := iterator.Next()
		if err != nil {
			continue
		}
		var weapon models.Weapon
		json.Unmarshal(result.Value, &weapon)
		weapons = append(weapons, &weapon)
	}

	return weapons, nil
}

// ─────────────────────────────────────────────────────────────
// ORDER FUNCTIONS — PDC use hoga
//
// Flow:
//   BuyWeapon call hota hai
//   ├── Public ledger pe → ORDER_{id} mein sirf {id, buyerMSP, status} store hoga
//   │   Ye sab dekhein — proof ki order exist karta hai
//   │   Actual price/quantity/details nahi hoga yahan
//   │
//   └── PDC mein → RGL{BuyerMSP}PrivateCollection mein full order store hoga
//       Sirf RGL + us specific buyer ko milega
//       Buyer2 ko yahan sirf hash dikhega, data nahi
// ─────────────────────────────────────────────────────────────

// BuyWeapon — Buyer weapon kharidta hai
// Transient data mein quantity pass karni hogi:
//   {"quantity": "5"}
func (c *DefenseTradeContract) BuyWeapon(
	ctx contractapi.TransactionContextInterface,
	orderId, weaponId string,
) (*models.Order, error) {

	// ── Caller identity ──────────────────────────────────────
	buyerMsp, err := ctx.GetClientIdentity().GetMSPID()
	if err != nil {
		return nil, fmt.Errorf("MSP ID error: %v", err)
	}
	if buyerMsp == "RGLMSP" {
		return nil, fmt.Errorf("RGL cannot buy weapons")
	}

	// ── Transient data se quantity lo ────────────────────────
	// Quantity transient mein isliye ki proposal ke saath
	// har peer pe nahi jaati — sirf PDC members ko milti hai
	transient, err := ctx.GetStub().GetTransient()
	if err != nil {
		return nil, fmt.Errorf("transient data error: %v", err)
	}
	quantityBytes, ok := transient["quantity"]
	if !ok {
		return nil, fmt.Errorf("transient data mein 'quantity' chahiye")
	}
	var quantity int
	if err := json.Unmarshal(quantityBytes, &quantity); err != nil {
		return nil, fmt.Errorf("quantity parse error: %v", err)
	}
	if quantity <= 0 {
		return nil, fmt.Errorf("quantity 0 se zyada honi chahiye")
	}

	// ── Weapon check — public state se ───────────────────────
	weaponData, err := ctx.GetStub().GetState("WEAPON_" + weaponId)
	if err != nil || weaponData == nil {
		return nil, fmt.Errorf("weapon %s not found", weaponId)
	}

	var weapon models.Weapon
	json.Unmarshal(weaponData, &weapon)

	if weapon.Status != "available" {
		return nil, fmt.Errorf("weapon %s is not available", weaponId)
	}
	if weapon.Quantity < quantity {
		return nil, fmt.Errorf("insufficient quantity: available %d, requested %d",
			weapon.Quantity, quantity)
	}

	// ── Duplicate order check ─────────────────────────────────
	existing, _ := ctx.GetStub().GetState("ORDER_" + orderId)
	if existing != nil {
		return nil, fmt.Errorf("order %s already exists", orderId)
	}

	now := time.Now().UTC().Format(time.RFC3339)

	// ── PDC mein full order store karo ───────────────────────
	// Sirf RGL + is buyer ko dikhega
	collection := collectionName(buyerMsp)

	privateOrder := models.PrivateOrder{
		ID:         orderId,
		WeaponID:   weaponId,
		WeaponName: weapon.Name,
		BuyerID:    buyerMsp,
		BuyerMSP:   buyerMsp,
		Quantity:   quantity,
		TotalPrice: weapon.Price * float64(quantity),
		Status:     "pending",
		CreatedAt:  now,
		UpdatedAt:  now,
	}

	privateOrderJSON, _ := json.Marshal(privateOrder)
	if err := ctx.GetStub().PutPrivateData(
		collection,
		"ORDER_"+orderId,
		privateOrderJSON,
	); err != nil {
		return nil, fmt.Errorf("PDC mein order save failed (%s): %v", collection, err)
	}

	// ── Public ledger pe sirf proof store karo ───────────────
	// Price, quantity, weapon name — kuch nahi hoga yahan
	// Sirf itna ki order exist karta hai aur kis buyer ka hai
	publicOrder := models.Order{
		ID:        orderId,
		WeaponID:  weaponId,
		BuyerMSP:  buyerMsp,
		Status:    "pending",
		CreatedAt: now,
		UpdatedAt: now,
	}

	publicOrderJSON, _ := json.Marshal(publicOrder)
	if err := ctx.GetStub().PutState("ORDER_"+orderId, publicOrderJSON); err != nil {
		return nil, fmt.Errorf("public state mein order save failed: %v", err)
	}

	// ── PDC ka hash public ledger pe store karo ──────────────
	// Ye Buyer2 ko dikhega — proof ki kuch hua, lekin data nahi
	hash := sha256.Sum256(privateOrderJSON)
	if err := ctx.GetStub().PutState(
		"ORDER_HASH_"+orderId,
		hash[:],
	); err != nil {
		return nil, fmt.Errorf("hash store failed: %v", err)
	}

	// ── Weapon quantity update karo — public state ────────────
	weapon.Quantity -= quantity
	if weapon.Quantity == 0 {
		weapon.Status = "sold"
	}
	weaponJSON, _ := json.Marshal(weapon)
	ctx.GetStub().PutState("WEAPON_"+weaponId, weaponJSON)

	// ── Caller ko public order wapas karo ─────────────────────
	// Private order nahi — warna response mein leak ho jaayega
	return &publicOrder, nil
}

// GetOrder — PDC se full order lo
// Sirf RGL ya us buyer ko milega jiska order hai
// Baaki buyers ko "access denied" aayega
func (c *DefenseTradeContract) GetOrder(
	ctx contractapi.TransactionContextInterface,
	orderId string,
) (*models.PrivateOrder, error) {

	callerMsp, err := ctx.GetClientIdentity().GetMSPID()
	if err != nil {
		return nil, fmt.Errorf("MSP ID error: %v", err)
	}

	// Pehle public state se buyer MSP nikalo
	publicData, err := ctx.GetStub().GetState("ORDER_" + orderId)
	if err != nil || publicData == nil {
		return nil, fmt.Errorf("order %s not found", orderId)
	}

	var publicOrder models.Order
	json.Unmarshal(publicData, &publicOrder)

	// RGL ya us specific buyer hi access kar sakta hai
	if callerMsp != "RGLMSP" && callerMsp != publicOrder.BuyerMSP {
		return nil, fmt.Errorf(
			"access denied: %s is not authorized to view order %s",
			callerMsp, orderId,
		)
	}

	// Collection determine karo — buyer ka MSP se
	collection := collectionName(publicOrder.BuyerMSP)

	privateData, err := ctx.GetStub().GetPrivateData(collection, "ORDER_"+orderId)
	if err != nil {
		return nil, fmt.Errorf("PDC se order read failed: %v", err)
	}
	if privateData == nil {
		return nil, fmt.Errorf("order %s PDC mein nahi mila (collection: %s)", orderId, collection)
	}

	var order models.PrivateOrder
	json.Unmarshal(privateData, &order)
	return &order, nil
}

// GetOrderPublic — Koi bhi call kar sakta hai
// Sirf public proof milega — order exist karta hai, buyer kaun hai, status kya hai
// Price, quantity, weapon name — nahi milega
func (c *DefenseTradeContract) GetOrderPublic(
	ctx contractapi.TransactionContextInterface,
	orderId string,
) (*models.Order, error) {

	data, err := ctx.GetStub().GetState("ORDER_" + orderId)
	if err != nil || data == nil {
		return nil, fmt.Errorf("order %s not found", orderId)
	}

	var order models.Order
	json.Unmarshal(data, &order)
	return &order, nil
}

// GetOrderHash — Koi bhi dekh sakta hai ki kuch hua
// Buyer2 ye call kar sakta hai verify karne ke liye
// Actual data nahi milega — sirf SHA256 hash
func (c *DefenseTradeContract) GetOrderHash(
	ctx contractapi.TransactionContextInterface,
	orderId string,
) (string, error) {

	hashBytes, err := ctx.GetStub().GetState("ORDER_HASH_" + orderId)
	if err != nil || hashBytes == nil {
		return "", fmt.Errorf("hash not found for order %s", orderId)
	}

	return fmt.Sprintf("%x", hashBytes), nil
}

// GetMyOrders — Buyer apne saare orders dekhe (PDC se)
func (c *DefenseTradeContract) GetMyOrders(
	ctx contractapi.TransactionContextInterface,
) ([]*models.PrivateOrder, error) {

	callerMsp, err := ctx.GetClientIdentity().GetMSPID()
	if err != nil {
		return nil, fmt.Errorf("MSP ID error: %v", err)
	}

	// RGL GetAllOrders use kare
	if callerMsp == "RGLMSP" {
		return nil, fmt.Errorf("RGL ke liye GetAllOrdersRGL use karo")
	}

	collection := collectionName(callerMsp)

	iterator, err := ctx.GetStub().GetPrivateDataByRange(
		collection,
		"ORDER_",
		"ORDER_~",
	)
	if err != nil {
		return nil, fmt.Errorf("PDC query failed: %v", err)
	}
	defer iterator.Close()

	var orders []*models.PrivateOrder
	for iterator.HasNext() {
		result, err := iterator.Next()
		if err != nil {
			continue
		}
		var order models.PrivateOrder
		json.Unmarshal(result.Value, &order)
		orders = append(orders, &order)
	}

	return orders, nil
}

// GetAllOrdersRGL — Sirf RGL call kar sakta hai
// RGL har buyer ke saath har collection mein member hai
// Toh wo sabke orders dekh sakta hai
func (c *DefenseTradeContract) GetAllOrdersRGL(
	ctx contractapi.TransactionContextInterface,
	buyerMSP string,
) ([]*models.PrivateOrder, error) {

	callerMsp, err := ctx.GetClientIdentity().GetMSPID()
	if err != nil {
		return nil, fmt.Errorf("MSP ID error: %v", err)
	}
	if callerMsp != "RGLMSP" {
		return nil, fmt.Errorf("only RGL can call GetAllOrdersRGL")
	}

	collection := collectionName(buyerMSP)

	iterator, err := ctx.GetStub().GetPrivateDataByRange(
		collection,
		"ORDER_",
		"ORDER_~",
	)
	if err != nil {
		return nil, fmt.Errorf("PDC query failed for %s: %v", collection, err)
	}
	defer iterator.Close()

	var orders []*models.PrivateOrder
	for iterator.HasNext() {
		result, err := iterator.Next()
		if err != nil {
			continue
		}
		var order models.PrivateOrder
		json.Unmarshal(result.Value, &order)
		orders = append(orders, &order)
	}

	return orders, nil
}

// ApproveOrder — RGL order approve karta hai
// Dono jagah update hoga — public state + PDC
func (c *DefenseTradeContract) ApproveOrder(
	ctx contractapi.TransactionContextInterface,
	orderId string,
) (*models.Order, error) {

	msp, _ := ctx.GetClientIdentity().GetMSPID()
	if msp != "RGLMSP" {
		return nil, fmt.Errorf("only RGL can approve orders")
	}

	// Public state se order lo
	publicData, err := ctx.GetStub().GetState("ORDER_" + orderId)
	if err != nil || publicData == nil {
		return nil, fmt.Errorf("order %s not found", orderId)
	}

	var publicOrder models.Order
	json.Unmarshal(publicData, &publicOrder)

	if publicOrder.Status != "pending" {
		return nil, fmt.Errorf("order %s is already %s", orderId, publicOrder.Status)
	}

	now := time.Now().UTC().Format(time.RFC3339)

	// ── Public state update karo ──────────────────────────────
	publicOrder.Status = "approved"
	publicOrder.UpdatedAt = now
	publicOrderJSON, _ := json.Marshal(publicOrder)
	ctx.GetStub().PutState("ORDER_"+orderId, publicOrderJSON)

	// ── PDC mein bhi update karo ──────────────────────────────
	collection := collectionName(publicOrder.BuyerMSP)

	privateData, err := ctx.GetStub().GetPrivateData(collection, "ORDER_"+orderId)
	if err == nil && privateData != nil {
		var privateOrder models.PrivateOrder
		json.Unmarshal(privateData, &privateOrder)
		privateOrder.Status = "approved"
		privateOrder.UpdatedAt = now
		privateOrderJSON, _ := json.Marshal(privateOrder)
		ctx.GetStub().PutPrivateData(collection, "ORDER_"+orderId, privateOrderJSON)

		// Hash bhi update karo
		hash := sha256.Sum256(privateOrderJSON)
		ctx.GetStub().PutState("ORDER_HASH_"+orderId, hash[:])
	}

	return &publicOrder, nil
}
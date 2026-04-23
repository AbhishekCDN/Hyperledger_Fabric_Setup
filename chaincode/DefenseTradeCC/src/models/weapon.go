// package models

// // Weapon — RGL ka weapon listing
// type Weapon struct {
//     ID          string  `json:"id"`
//     Name        string  `json:"name"`
//     Description string  `json:"description"`
//     Price       float64 `json:"price"`
//     Quantity    int     `json:"quantity"`
//     Status      string  `json:"status"`   // available, sold
//     ListedBy    string  `json:"listedBy"` // RGL MSP ID
//     CreatedAt   string  `json:"createdAt"`
// }

// // Order — Buyer ka purchase order
// type Order struct {
//     ID         string  `json:"id"`
//     WeaponID   string  `json:"weaponId"`
//     WeaponName string  `json:"weaponName"`
//     BuyerID    string  `json:"buyerId"`
//     BuyerMSP   string  `json:"buyerMsp"`
//     Quantity   int     `json:"quantity"`
//     TotalPrice float64 `json:"totalPrice"`
//     Status     string  `json:"status"`    // pending, approved, rejected
//     CreatedAt  string  `json:"createdAt"`
//     UpdatedAt  string  `json:"updatedAt"`
// }


package models

// Weapon — RGL ka weapon listing — sab dekhein (public state)
type Weapon struct {
	ID          string  `json:"id"`
	Name        string  `json:"name"`
	Description string  `json:"description"`
	Price       float64 `json:"price"`
	Quantity    int     `json:"quantity"`
	Status      string  `json:"status"`   // available, sold
	ListedBy    string  `json:"listedBy"` // RGL MSP ID
	CreatedAt   string  `json:"createdAt"`
}

// Order — Public ledger pe sirf hash/proof store hoga
// Actual data PDC mein hoga
type Order struct {
	ID         string `json:"id"`
	WeaponID   string `json:"weaponId"`
	BuyerMSP   string `json:"buyerMsp"`
	Status     string `json:"status"` // pending, approved, rejected
	CreatedAt  string `json:"createdAt"`
	UpdatedAt  string `json:"updatedAt"`
	// Actual sensitive data PDC mein hai
	// Ye sirf public proof hai ki order exist karta hai
}

// PrivateOrder — Sirf RGL + us buyer ko dikhega (PDC mein store hoga)
type PrivateOrder struct {
	ID         string  `json:"id"`
	WeaponID   string  `json:"weaponId"`
	WeaponName string  `json:"weaponName"`
	BuyerID    string  `json:"buyerId"`
	BuyerMSP   string  `json:"buyerMsp"`
	Quantity   int     `json:"quantity"`
	TotalPrice float64 `json:"totalPrice"`
	Status     string  `json:"status"` // pending, approved, rejected
	CreatedAt  string  `json:"createdAt"`
	UpdatedAt  string  `json:"updatedAt"`
}
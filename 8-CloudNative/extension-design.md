# Extension Design Document

## Extension Chosen

**GET /orders?customer_id=X** — Add a `customer_id` field to orders and allow callers to retrieve only orders belonging to a specific customer.

---

## The Contract

### HTTP Method + Path

`POST /orders`

### Request Body

```json
{
  "customer_id": "alice",
  "item": "widget",
  "quantity": 2
}
```

The `customer_id` field is required when creating an order.

### Success Response

- **Status Code:** `202 Accepted`
- **Body:**

```json
{
  "message": "Order accepted",
  "order_id": "abc-123"
}
```

---

### HTTP Method + Path

`GET /orders?customer_id={customer_id}`

#### Example

```http
GET /orders?customer_id=Alice
```

### Success Response

- **Status Code:** `200 OK`
- **Body:**

```json
[
  {
    "order_id": "abc-123",
    "customer_id": "Alice",
    "item": "widget",
    "quantity": 2
  },
  {
    "order_id": "xyz-456",
    "customer_id": "Alice",
    "item": "keyboard",
    "quantity": 3
  }
]
```

---

### Error Conditions

| Condition | Status Code | Body |
|---|---|---|
| `customer_id` missing from POST body | `400 Bad Request` | `{"error": "Missing required field: customer_id"}` |
| Request body is invalid JSON | `400 Bad Request` | `{"error": "Invalid request body"}` |
| `customer_id` query parameter missing on GET | `400 Bad Request` | `{"error": "Missing required query parameter: customer_id"}` |
| No matching orders found | `200 OK` | `[]` |

---

## Code Changes

### `app/orders/handler.py`

#### POST `/orders`

- Parse `customer_id` from the request body.
- Validate that `customer_id` exists.
- Include `customer_id` in the SQS message payload.
- Return `400 Bad Request` if `customer_id` is missing.

#### GET `/orders`

- Parse `customer_id` from query parameters.
- Validate that the parameter exists.
- Retrieve orders from DynamoDB.
- Filter results by matching `customer_id`.
- Return only matching orders.

No new route is required for implementation. Only the behavior of the existing handler changes.

---

### `app/processor/handler.py`

- Read `customer_id` from incoming SQS messages.
- Include `customer_id` when writing order records to DynamoDB.

#### Example DynamoDB Item

```json
{
  "order_id": "abc-123",
  "customer_id": "Alice",
  "item": "widget",
  "quantity": 2
}
```

---

## Pulumi / Infrastructure

### No New AWS Resources Required

The extension only modifies data stored in existing orders.

No new DynamoDB tables, Lambda functions, SQS queues, or other AWS resources are needed.

The `customer_id` field is simply an additional attribute stored within existing DynamoDB items, so no infrastructure configuration changes are required.

---

## Test Plan

### How will I know it works before the demo?

All tests are executed in Postman after running:

```bash
pulumi up
```

---

### Test 1 — Create Order for Alice

Request:

```json
{
  "customer_id": "alice",
  "item": "widget",
  "quantity": 2
}
```

**Expected Result:**

- `202 Accepted`

---

### Test 2 — Create Second Order for Alice

Create a second order for Alice after Test 1.

Request:

```json
{
  "customer_id": "alice",
  "item": "keyboard",
  "quantity": 2
}
```

**Expected Result:**

- `202 Accepted`

---

### Test 3 — Create Order for Bob

Create an order for Bob after adding Alice's orders to the table.

Request:

```json
{
  "customer_id": "bob",
  "item": "monitor",
  "quantity": 1
}
```

**Expected Result:**

- `202 Accepted`

---

### Test 4 — Retrieve Orders for Alice

Request:

```http
GET /orders?customer_id=alice
```

**Expected Result:**

- `200 OK`
- Response contains both of Alice's orders.
- Response does not contain Bob's order.

---

### Test 5 — Retrieve Orders for Bob

Request:

```http
GET /orders?customer_id=bob
```

**Expected Result:**

- `200 OK`
- Response contains only Bob's order.
- Response does not contain Alice's orders.

---

### Test 6 — Missing Query Parameter

Retrieve orders without specifying `customer_id`.

Request:

```http
GET /orders
```

**Expected Result:**

- `400 Bad Request`

Response:

```json
{
  "error": "Missing required query parameter: customer_id"
}
```

---

### Test 7 — Missing customer_id in POST

Create an order without providing `customer_id`.

Request:

```json
{
  "item": "widget",
  "quantity": 2
}
```

**Expected Result:**

- `400 Bad Request`

Response:

```json
{
  "error": "Missing required field: customer_id"
}
```

---

### Test 8 — customer_id Does Not Exist

Retrieve orders using a `customer_id` that does not exist in the table.

Request:

```http
GET /orders?customer_id="UserNotExists"
```

**Expected Result:**

- `200 OK`
- Response returns an empty list.

Example Response:

```json
[]
```

---

## Effort Estimate

**Estimated Time:** 45–70 minutes

| Task | Estimated Time |
|---|---:|
| Update POST validation and SQS payload | 10 min |
| Update Processor Lambda to store `customer_id` | 10 min |
| Update GET handler to require `customer_id` and filter results | 15 min |
| `pulumi up` and deployment verification | 10 min |
| Run Postman tests and debug issues | 15–25 min |

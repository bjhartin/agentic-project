Feature: Creating orders

  Customers place new orders. A new order starts out pending.

  @op:createOrder
  Scenario: A customer places an order
    When the customer places an order:
      | total | currency |
      | 12.50 | USD      |
    Then the order is created
    And the order has status pending

  @op:createOrder
  Scenario: An order with a malformed currency is rejected
    When the customer places an order:
      | total | currency |
      | 12.50 | usd      |
    Then the order is rejected

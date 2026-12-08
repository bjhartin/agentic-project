Feature: Replacing orders

  @op:replaceOrderById
  Scenario: A customer replaces an order
    Given these orders exist:
      | id        | status  | total | currency |
      | {uuid:o1} | pending | 12.50 | USD      |
    When the customer replaces order {uuid:o1}:
      | total | currency |
      | 20.00 | EUR      |
    Then the order is replaced

  @op:replaceOrderById
  Scenario: Replacing an unknown order finds nothing
    When the customer replaces order {uuid:missing}:
      | total | currency |
      | 20.00 | EUR      |
    Then the order is not found

  @op:replaceOrderById
  Scenario: Replacing an order with a malformed currency is rejected
    Given these orders exist:
      | id        | status  | total | currency |
      | {uuid:o1} | pending | 12.50 | USD      |
    When the customer replaces order {uuid:o1}:
      | total | currency |
      | 20.00 | euro     |
    Then the order is rejected

  @op:replaceOrderById
  Scenario: Replacing an order that has already shipped is refused
    Given these orders exist:
      | id        | status  | total | currency | shippedAt |
      | {uuid:o1} | shipped | 12.50 | USD      | {now}     |
    When the customer replaces order {uuid:o1}:
      | total | currency |
      | 20.00 | EUR      |
    Then the order is already shipped

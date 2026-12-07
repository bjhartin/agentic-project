Feature: Reading orders

  @op:getOrderById
  Scenario: A placed order can be read back
    Given these orders exist:
      | id        | status  | total | currency |
      | {uuid:o1} | pending | 12.50 | USD      |
    When the customer reads order {uuid:o1}
    Then the order has status pending

  @op:getOrderById
  Scenario: Reading an unknown order finds nothing
    When the customer reads order {uuid:missing}
    Then the order is not found

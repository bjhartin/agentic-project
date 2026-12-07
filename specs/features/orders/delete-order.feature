Feature: Deleting orders

  @op:deleteOrderById
  Scenario: A customer deletes an order
    Given these orders exist:
      | id        | status  | total | currency |
      | {uuid:o1} | pending | 12.50 | USD      |
    When the customer deletes order {uuid:o1}
    Then the order is deleted

  @op:deleteOrderById
  Scenario: Deleting an unknown order finds nothing
    When the customer deletes order {uuid:missing}
    Then the order is not found

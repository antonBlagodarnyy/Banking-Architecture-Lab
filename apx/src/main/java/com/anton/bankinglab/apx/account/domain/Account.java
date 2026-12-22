package com.anton.bankinglab.apx.account.domain;

import com.anton.bankinglab.apx.customer.domain.Customer;
import jakarta.persistence.*;
import java.math.BigDecimal;

@Entity
@Table(name = "accounts")
public class Account {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;

    @Column(name = "iban", nullable = false, unique = true, length = 34)
    private String iban;

    @Enumerated(EnumType.STRING)
    @Column(name = "type", nullable = false, length = 20)
    private AccountType type;

    @Column(name = "balance", nullable = false, precision = 19, scale = 2)
    private BigDecimal balance;

    @Column(name = "currency", nullable = false, length = 3)
    private String currency;

    @Enumerated(EnumType.STRING)
    @Column(name = "status", nullable = false, length = 20)
    private AccountStatus status;

    @ManyToOne(fetch = FetchType.LAZY, optional = false)
    @JoinColumn(name = "customer_id", nullable = false)
    private Customer customer;

    protected Account() {
    }

    public Account(String iban, AccountType type, BigDecimal balance, String currency, AccountStatus status, Customer customer) {
        this.iban = iban;
        this.type = type;
        this.balance = balance;
        this.currency = currency;
        this.status = status;
        this.customer = customer;
    }

    // Getters, setters y métodos de dominio (p. ej. debit / credit)
}

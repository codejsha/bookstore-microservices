package com.codejsha.bookstore.settlement.infrastructure.support

import com.codejsha.bookstore.settlement.config.properties.PaymentDbProperties
import com.codejsha.bookstore.settlement.config.properties.SettlementBatchProperties
import com.codejsha.platform.shared.vault.VaultCredentialBinding
import com.codejsha.platform.shared.vault.VaultCredentialFile
import com.codejsha.platform.shared.vault.VaultCredentialWatcher
import com.zaxxer.hikari.HikariConfig
import com.zaxxer.hikari.HikariDataSource
import org.springframework.beans.factory.annotation.Qualifier
import org.springframework.boot.autoconfigure.condition.ConditionalOnBooleanProperty
import org.springframework.context.annotation.Bean
import org.springframework.context.annotation.Configuration

@Configuration
@ConditionalOnBooleanProperty("settlement.batch.enabled")
class PaymentDataSourceConfig {

    @Bean(name = ["paymentDataSource"])
    fun paymentDataSource(
        settlement: SettlementBatchProperties,
        credentials: PaymentDbProperties,
    ): HikariDataSource {
        val conn = settlement.paymentDb
        val vaultCredentials =
            VaultCredentialFile.read(
                VaultCredentialConfig.PAYMENT_DB_SECRETS_FILE,
                VaultCredentialConfig.PAYMENT_DB_USERNAME_KEY,
                VaultCredentialConfig.PAYMENT_DB_PASSWORD_KEY,
            )
        val config = HikariConfig().apply {
            jdbcUrl = "jdbc:postgresql://${conn.host}:${conn.port}/${credentials.name}?${conn.params}"
            username = vaultCredentials?.username ?: credentials.username
            password = vaultCredentials?.password ?: credentials.password
            driverClassName = "org.postgresql.Driver"
            poolName = "settlement-payment-ro"
            maximumPoolSize = 2
            minimumIdle = 0
            isReadOnly = true
            isAutoCommit = true
            connectionTimeout = 10_000
        }
        return HikariDataSource(config)
    }

    @Bean(initMethod = "start", destroyMethod = "stop")
    fun paymentVaultCredentialWatcher(
        @Qualifier("paymentDataSource") paymentDataSource: HikariDataSource,
    ): VaultCredentialWatcher =
        VaultCredentialWatcher(
            listOf(
                VaultCredentialBinding(
                    VaultCredentialConfig.PAYMENT_DB_SECRETS_FILE,
                    VaultCredentialConfig.PAYMENT_DB_USERNAME_KEY,
                    VaultCredentialConfig.PAYMENT_DB_PASSWORD_KEY,
                ) { paymentDataSource },
            ),
        )
}

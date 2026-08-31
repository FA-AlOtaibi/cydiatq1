import SwiftUI
import Foundation

struct BankTransaction: Identifiable, Codable {
    let id: UUID
    let title: String
    let subtitle: String
    let amount: Decimal
    let date: Date
    let kind: Kind
    enum Kind: String, Codable { case credit, debit }
}

struct BankCard: Identifiable, Codable {
    let id: UUID
    var network: String
    var last4: String
    var holder: String
    var expiry: String
    var isFrozen: Bool
    var onlineEnabled: Bool
    var dailyLimit: Decimal
}

@MainActor
final class BankingStore: ObservableObject {
    @Published var cashBalance: Decimal = 0
    @Published var creditLimit: Decimal = 500_000
    @Published var usedCredit: Decimal = 0
    @Published var transactions: [BankTransaction] = [
        .init(id: UUID(), title: "Owner Credit Facility", subtitle: "Approved facility", amount: 500_000, date: Date(), kind: .credit)
    ]
    @Published var cards: [BankCard] = []
    @Published var selectedTab = 0
    var availableCredit: Decimal { max(0, creditLimit - usedCredit) }
    var totalAvailable: Decimal { cashBalance + availableCredit }

    func send(amount: Decimal, to recipient: String) throws {
        guard amount > 0 else { throw BankingError.invalidAmount }
        guard amount <= totalAvailable else { throw BankingError.insufficientFunds }
        var remaining = amount
        if cashBalance > 0 {
            let cashPart = min(cashBalance, remaining)
            cashBalance -= cashPart
            remaining -= cashPart
        }
        if remaining > 0 { usedCredit += remaining }
        transactions.insert(.init(id: UUID(), title: "Transfer to \(recipient)", subtitle: "Completed in app ledger", amount: amount, date: Date(), kind: .debit), at: 0)
    }

    func issueCardRequest(network: String) {
        guard cards.isEmpty else { return }
        cards.append(.init(id: UUID(), network: network, last4: "••••", holder: "FAHAD", expiry: "--/--", isFrozen: false, onlineEnabled: true, dailyLimit: 25_000))
    }

    enum BankingError: LocalizedError {
        case invalidAmount, insufficientFunds
        var errorDescription: String? {
            switch self {
            case .invalidAmount: return "Enter a valid amount."
            case .insufficientFunds: return "Available balance is insufficient."
            }
        }
    }
}

func money(_ value: Decimal) -> String {
    let f = NumberFormatter()
    f.numberStyle = .currency
    f.currencyCode = "SAR"
    f.maximumFractionDigits = 2
    return f.string(from: NSDecimalNumber(decimal: value)) ?? "SAR 0.00"
}

@main
struct FahadDigitalBankApp: App {
    @StateObject private var store = BankingStore()
    var body: some Scene {
        WindowGroup { RootView().environmentObject(store) }
    }
}

struct RootView: View {
    @EnvironmentObject var store: BankingStore
    var body: some View {
        TabView(selection: $store.selectedTab) {
            DashboardView().tabItem { Label("Home", systemImage: "house.fill") }.tag(0)
            TransferView().tabItem { Label("Transfer", systemImage: "arrow.left.arrow.right") }.tag(1)
            CardsView().tabItem { Label("Cards", systemImage: "creditcard.fill") }.tag(2)
            ActivityView().tabItem { Label("Activity", systemImage: "list.bullet.rectangle") }.tag(3)
        }
        .tint(.primary)
    }
}

struct DashboardView: View {
    @EnvironmentObject var store: BankingStore
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    HStack {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Good afternoon").font(.subheadline).foregroundStyle(.secondary)
                            Text("Fahad").font(.title2.bold())
                        }
                        Spacer()
                        Image(systemName: "person.crop.circle.fill").font(.system(size: 34))
                    }
                    VStack(alignment: .leading, spacing: 14) {
                        Text("TOTAL AVAILABLE").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                        Text(money(store.totalAvailable)).font(.system(size: 38, weight: .semibold, design: .rounded)).minimumScaleFactor(0.7)
                        Divider()
                        HStack {
                            VStack(alignment: .leading) { Text("Cash").font(.caption).foregroundStyle(.secondary); Text(money(store.cashBalance)).font(.headline) }
                            Spacer()
                            VStack(alignment: .trailing) { Text("Credit available").font(.caption).foregroundStyle(.secondary); Text(money(store.availableCredit)).font(.headline) }
                        }
                    }
                    .padding(22)
                    .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 26, style: .continuous))
                    HStack(spacing: 12) {
                        quick("Send", "arrow.up.right", 1)
                        quick("Cards", "creditcard", 2)
                    }
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Credit facility").font(.headline)
                        ProgressView(value: NSDecimalNumber(decimal: store.usedCredit).doubleValue, total: NSDecimalNumber(decimal: store.creditLimit).doubleValue)
                        HStack { Text("Used \(money(store.usedCredit))"); Spacer(); Text("Limit \(money(store.creditLimit))") }
                            .font(.footnote).foregroundStyle(.secondary)
                    }
                    .padding(18)
                    .background(Color.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 20))
                    Text("Recent activity").font(.headline)
                    ForEach(Array(store.transactions.prefix(5))) { tx in TransactionRow(tx: tx) }
                }.padding()
            }
            .navigationBarHidden(true)
        }
    }
    private func quick(_ title: String, _ icon: String, _ tab: Int) -> some View {
        Button { store.selectedTab = tab } label: {
            VStack(spacing: 8) { Image(systemName: icon).font(.title3); Text(title).font(.caption.weight(.medium)) }
                .frame(maxWidth: .infinity).padding(.vertical, 15).background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 18))
        }.buttonStyle(.plain)
    }
}

struct TransactionRow: View {
    let tx: BankTransaction
    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: tx.kind == .credit ? "arrow.down.left" : "arrow.up.right")
                .frame(width: 42, height: 42).background(Color.primary.opacity(0.06), in: Circle())
            VStack(alignment: .leading) { Text(tx.title).font(.subheadline.weight(.medium)); Text(tx.subtitle).font(.caption).foregroundStyle(.secondary) }
            Spacer()
            Text((tx.kind == .credit ? "+" : "−") + money(tx.amount)).font(.subheadline.weight(.semibold))
        }
    }
}

struct TransferView: View {
    @EnvironmentObject var store: BankingStore
    @State private var recipient = ""
    @State private var amount = ""
    @State private var status = ""
    var body: some View {
        NavigationStack {
            Form {
                Section("New transfer") {
                    TextField("Recipient / IBAN / mobile", text: $recipient)
                    TextField("Amount (SAR)", text: $amount).keyboardType(.decimalPad)
                    Button("Review & send") { send() }.disabled(recipient.trimmingCharacters(in: .whitespaces).isEmpty)
                }
                Section("Available") { Text(money(store.totalAvailable)).font(.title2.bold()) }
                if !status.isEmpty { Section { Text(status) } }
                Section { Text("External settlement requires a connected licensed payment provider.").font(.footnote).foregroundStyle(.secondary) }
            }.navigationTitle("Transfer")
        }
    }
    private func send() {
        guard let d = Decimal(string: amount.replacingOccurrences(of: ",", with: "")) else { status = "Enter a valid amount."; return }
        do { try store.send(amount: d, to: recipient); status = "Transfer recorded successfully."; amount = ""; recipient = "" } catch { status = error.localizedDescription }
    }
}

struct CardsView: View {
    @EnvironmentObject var store: BankingStore
    @State private var network = "Visa"
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 18) {
                    if let card = store.cards.first {
                        VStack(alignment: .leading, spacing: 24) {
                            HStack { Text(card.network.uppercased()).font(.headline); Spacer(); Image(systemName: "wave.3.right") }
                            Spacer(minLength: 20)
                            Text("•••• •••• •••• \(card.last4)").font(.title3.monospaced())
                            HStack { Text(card.holder).font(.caption); Spacer(); Text("EXP \(card.expiry)").font(.caption) }
                        }
                        .padding(24).frame(maxWidth: .infinity, minHeight: 210, alignment: .leading)
                        .background(Color.primary, in: RoundedRectangle(cornerRadius: 28)).foregroundStyle(Color(uiColor: .systemBackground))
                        Label("Issuer connection required for real activation", systemImage: "lock.shield")
                            .frame(maxWidth: .infinity, alignment: .leading).padding()
                            .background(Color.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 20))
                    } else {
                        VStack(spacing: 16) {
                            Image(systemName: "creditcard").font(.system(size: 48))
                            Text("Issue a card").font(.title2.bold())
                            Picker("Network", selection: $network) { Text("Visa").tag("Visa"); Text("Mastercard").tag("Mastercard") }.pickerStyle(.segmented)
                            Button("Create card request") { store.issueCardRequest(network: network) }.buttonStyle(.borderedProminent)
                            Text("Real PAN/CVV credentials can only be returned by a connected licensed Visa/Mastercard issuer.")
                                .font(.footnote).foregroundStyle(.secondary).multilineTextAlignment(.center)
                        }.padding(24)
                    }
                }.padding()
            }.navigationTitle("Cards")
        }
    }
}

struct ActivityView: View {
    @EnvironmentObject var store: BankingStore
    var body: some View {
        NavigationStack { List(store.transactions) { TransactionRow(tx: $0).padding(.vertical, 5) }.navigationTitle("Activity") }
    }
}

import SwiftUI

struct DeviceEditorSheet: View {
    @Bindable var vault: VaultViewModel
    let existingDevice: ManagedDevice?

    @Environment(\.dismiss) private var dismiss

    @State private var name: String = ""
    @State private var ownerLabel: String = L10n.tr("device.default_shared_owner")
    @State private var kind: DeviceKind = .iPad
    @State private var format: PasscodeFormat = .sixDigitNumeric
    @State private var customLength: Int = 8
    @State private var avoidSequential: Bool = true
    @State private var avoidRepeated: Bool = true
    @State private var reminderIntervalDays: Int = 14
    @State private var reminderTime: Date = Calendar.current.date(bySettingHour: 21, minute: 30, second: 0, of: Date()) ?? Date()
    @State private var initialPasscode: String = ""
    @State private var errorMessage: String?

    private var intervalPresets: [(title: String, days: Int)] {
        [
            (L10n.tr("device_editor.preset.off"), 0),
            (L10n.tr("device_editor.preset.7d"), 7),
            (L10n.tr("device_editor.preset.14d"), 14),
            (L10n.tr("device_editor.preset.30d"), 30)
        ]
    }

    var body: some View {
        NavigationStack {
            Form {
                Section(L10n.tr("device_editor.sec.basic")) {
                    TextField(L10n.tr("device_editor.name_placeholder"), text: $name)
                    TextField(L10n.tr("device_editor.owner_placeholder"), text: $ownerLabel)
                    Picker(L10n.tr("device_editor.kind_label"), selection: $kind) {
                        ForEach(DeviceKind.allCases) { item in
                            Label(item.displayName, systemImage: item.sfSymbol).tag(item)
                        }
                    }
                }

                Section {
                    Picker(L10n.tr("device_editor.interval_label"), selection: $reminderIntervalDays) {
                        ForEach(intervalPresets, id: \.days) { preset in
                            Text(preset.title).tag(preset.days)
                        }
                    }

                    if reminderIntervalDays > 0 {
                        Stepper(L10n.tr("device_editor.custom_days_fmt", reminderIntervalDays), value: $reminderIntervalDays, in: 1...180)
                        DatePicker(L10n.tr("device_editor.reminder_time"), selection: $reminderTime, displayedComponents: .hourAndMinute)
                    }
                } header: {
                    Text(L10n.tr("device_editor.sec.reminder"))
                } footer: {
                    Text(L10n.tr("device_editor.reminder_footer"))
                }

                Section(L10n.tr("device_editor.sec.policy")) {
                    Picker(L10n.tr("device_editor.format_label"), selection: $format) {
                        ForEach(PasscodeFormat.allCases) { item in
                            Text(item.displayName).tag(item)
                        }
                    }
                    if format.supportsCustomLength {
                        Stepper(L10n.tr("device_editor.length_fmt", customLength), value: $customLength, in: 4...12)
                    }
                    Toggle(L10n.tr("device_editor.avoid_seq"), isOn: $avoidSequential)
                    Toggle(L10n.tr("device_editor.avoid_rep"), isOn: $avoidRepeated)
                }

                if existingDevice == nil {
                    Section {
                        TextField(L10n.tr("device_editor.initial_placeholder"), text: $initialPasscode)
                            .keyboardType(format == .alphanumeric ? .asciiCapable : .numberPad)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .font(.system(.body, design: .monospaced))
                    } header: {
                        Text(L10n.tr("device_editor.sec.initial"))
                    } footer: {
                        Text(L10n.tr("device_editor.initial_footer"))
                    }
                }

                if let errorMessage {
                    Section {
                        Text(errorMessage)
                            .foregroundStyle(.red)
                    }
                }
            }
            .navigationTitle(existingDevice == nil ? L10n.tr("device_editor.title.add") : L10n.tr("device_editor.title.edit"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(L10n.tr("common.cancel")) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(L10n.tr("common.save")) { save() }
                        .bold()
                        .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
            .onAppear {
                loadExistingIfNeeded()
            }
        }
    }

    private func loadExistingIfNeeded() {
        guard let existingDevice else { return }
        name = existingDevice.name
        ownerLabel = existingDevice.ownerLabel
        kind = existingDevice.kind
        format = existingDevice.policy.format
        customLength = existingDevice.policy.customLength
        avoidSequential = existingDevice.policy.avoidSequentialDigits
        avoidRepeated = existingDevice.policy.avoidRepeatedDigits
        reminderIntervalDays = existingDevice.reminderIntervalDays
        reminderTime = Calendar.current.date(
            bySettingHour: existingDevice.reminderHour,
            minute: existingDevice.reminderMinute,
            second: 0,
            of: Date()
        ) ?? Date()
    }

    private func save() {
        errorMessage = nil
        let policy = PasscodePolicy(
            format: format,
            customLength: customLength,
            avoidSequentialDigits: avoidSequential,
            avoidRepeatedDigits: avoidRepeated
        )
        let comps = Calendar.current.dateComponents([.hour, .minute], from: reminderTime)
        let hour = comps.hour ?? 21
        let minute = comps.minute ?? 30

        do {
            if let existingDevice {
                try vault.updateDevice(
                    id: existingDevice.id,
                    name: name,
                    ownerLabel: ownerLabel,
                    kind: kind,
                    policy: policy,
                    reminderIntervalDays: reminderIntervalDays,
                    reminderHour: hour,
                    reminderMinute: minute
                )
            } else {
                try vault.addDevice(
                    name: name,
                    ownerLabel: ownerLabel,
                    kind: kind,
                    policy: policy,
                    reminderIntervalDays: reminderIntervalDays,
                    reminderHour: hour,
                    reminderMinute: minute,
                    initialPasscode: initialPasscode
                )
            }
            dismiss()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

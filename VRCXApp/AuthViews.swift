import SwiftUI

struct LoginView: View {
    @EnvironmentObject private var session: AppSession
    @State private var username = ""
    @State private var password = ""

    var body: some View {
        NavigationStack {
            Form {
                Section("VRChat 账号") {
                    TextField("用户名或邮箱", text: $username)
                        .textContentType(.username)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()

                    SecureField("密码", text: $password)
                        .textContentType(.password)
                }

                if let error = session.errorMessage {
                    Section {
                        Text(error)
                            .font(.footnote)
                            .foregroundStyle(.red)
                    }
                }

                Section {
                    Button {
                        Task {
                            await session.login(username: username, password: password)
                        }
                    } label: {
                        HStack {
                            Spacer()
                            if session.authState == .loggingIn {
                                ProgressView()
                            } else {
                                Text("登录").bold()
                            }
                            Spacer()
                        }
                    }
                    .disabled(username.isEmpty || password.isEmpty || session.authState == .loggingIn)
                }

                Section {
                    Text("非官方客户端，仅使用 VRChat 官方 API。账号密码只用于换取 Cookie，不会保存在本地。")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("VRCX")
        }
    }
}

struct TwoFactorView: View {
    private struct MethodOption: Identifiable {
        let id: String
        let title: String
    }

    @EnvironmentObject private var session: AppSession
    @State private var code = ""
    @State private var method = "totp"

    private var availableMethods: [MethodOption] {
        let methods = session.twoFactorMethods
        var result: [MethodOption] = []

        if methods.isEmpty || methods.contains("totp") {
            result.append(MethodOption(id: "totp", title: "验证器 App"))
        }
        if methods.contains("emailOtp") {
            result.append(MethodOption(id: "emailOtp", title: "邮箱验证码"))
        }
        if methods.contains("otp") {
            result.append(MethodOption(id: "otp", title: "恢复码"))
        }

        return result.isEmpty ? [MethodOption(id: "totp", title: "验证器 App")] : result
    }

    private var codeTitle: String {
        switch method {
        case "emailOtp":
            return "邮箱验证码"
        case "otp":
            return "恢复码"
        default:
            return "6 位验证码"
        }
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("两步验证") {
                    if availableMethods.count > 1 {
                        Picker("验证方式", selection: $method) {
                            ForEach(availableMethods, id: \.id) { item in
                                Text(item.title).tag(item.id)
                            }
                        }
                    }

                    TextField(codeTitle, text: $code)
                        .keyboardType(.numberPad)
                        .textContentType(.oneTimeCode)

                    Button("验证") {
                        Task {
                            await session.verifyTwoFactor(code: code, method: method)
                        }
                    }
                    .disabled(code.count < 6)
                }

                if let error = session.errorMessage {
                    Section {
                        Text(error)
                            .font(.footnote)
                            .foregroundStyle(.red)
                    }
                }
            }
            .navigationTitle("两步验证")
            .onAppear {
                if let first = availableMethods.first, !availableMethods.contains(where: { $0.id == method }) {
                    method = first.id
                }
            }
        }
    }
}

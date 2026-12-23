import SwiftUI
import UIKit
import VRCXCore

struct InstanceDetailView: View {
    @EnvironmentObject private var session: AppSession
    let location: String

    @State private var instance: Instance?
    @State private var errorText: String?

    var body: some View {
        List {
            if let instance = instance {
                Section("实例") {
                    LabeledContent("世界 ID", value: instance.worldId)
                    LabeledContent("实例 ID", value: instance.instanceId)

                    if let type = instance.type {
                        LabeledContent("类型", value: type)
                    }
                    if let region = instance.region {
                        LabeledContent("地区", value: region)
                    }
                    if let nUsers = instance.nUsers {
                        LabeledContent("当前人数", value: "\(nUsers)")
                    }
                    if let capacity = instance.capacity {
                        LabeledContent("容量", value: "\(capacity)")
                    }
                    if let full = instance.full {
                        LabeledContent("已满", value: full ? "是" : "否")
                    }
                }

                Section {
                    if let url = launchURL(for: instance) {
                        Link("在 VRChat 中打开", destination: url)
                    }

                    Button("复制实例地址") {
                        UIPasteboard.general.string = location
                    }
                }
            } else if let errorText = errorText {
                Section {
                    Text(errorText)
                        .foregroundStyle(.red)
                }
            } else {
                Section {
                    HStack {
                        Spacer()
                        ProgressView()
                        Spacer()
                    }
                }
            }
        }
        .navigationTitle("实例")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            instance = await session.loadInstance(location: location)
            if instance == nil {
                errorText = session.errorMessage ?? "无法加载实例"
            }
        }
    }

    private func launchURL(for instance: Instance) -> URL? {
        var components = URLComponents(string: "https://vrchat.com/home/launch")
        components?.queryItems = [
            URLQueryItem(name: "worldId", value: instance.worldId),
            URLQueryItem(name: "instanceId", value: instance.instanceId)
        ]
        return components?.url
    }
}

//
//  Changelog.swift
//  更新日志：每个版本改了什么，点开就能看
//

import SwiftUI

struct ChangelogEntry: Identifiable {
    var id: String { version }
    let version: String
    let date: String
    let title: String
    let items: [String]
}

enum Changelog {
    static let entries: [ChangelogEntry] = [
        ChangelogEntry(version: "1.8", date: "2026-11-30", title: "分段气泡 + 局域网自动找",
                       items: [
                        "小鱼回话自动拆成多条气泡：换行必断、段内按句断，一条一条按说话节奏蹦出来，接近 QQ 的分段发送",
                        "过滤掉「🤔 思考」过程文字，气泡里只留小鱼真正说出口的话",
                        "AI 伴侣页新增「自动搜索局域网内的小鱼」：换 WiFi / 改连热点后一键重找服务器地址，不用手抄 IP",
                        "修好对方气泡的小尖：小尖和气泡改成一笔连续轮廓，不再脱开成一条小杠",
                        "支持收表情包：小鱼发的图片 / 表情包会自动下载并显示成图片气泡（服务器 Key 需带 file 权限）",
                        "修发图变糊：相册原图直接原样保存，不再二次压缩；表情包等小图在气泡和大图页不再被强行放大"
                       ]),
        ChangelogEntry(version: "1.7", date: "2026-11-30", title: "搜索栏目（内置浏览器）",
                       items: [
                        "底部四个栏目变成：消息 / 通讯录 / 搜索 / 我，原来的发现位换成搜索",
                        "搜索栏目里内置网页浏览器，不用跳出星结就能浏览网页",
                        "搜关键词会用必应出结果；输入带点的网址（如 github.com）直接当网址打开",
                        "底部工具栏有后退、前进、刷新、用 Safari 打开、分享链接、回首页",
                        "首页放了 8 个常用站点快捷入口：百度、必应、B 站、知乎、微博、GitHub、淘宝、AstrBot 面板",
                        "http 网站被系统限制打不开时，会弹「用 Safari 打开」的按钮兜底"
                       ]),
        ChangelogEntry(version: "1.6", date: "2026-11-30", title: "自定义 + 聊天记录 + 修连接",
                       items: [
                        "底部第一个栏目从「星结」改成「消息」，四个栏目只剩三个（发现页先隐藏，以后再做）",
                        "朋友圈「发表」入口收窄：只有右下角那个胶囊按钮能进发表页，点封面别处不会再跳",
                        "可以换自己的头像（从相册选图）、改名字和个性签名",
                        "新增「对方资料」编辑：自己能给小鱼/好友改头像、昵称、签名，我会同步到通讯录",
                        "「我」页去掉卡包和服务入口；没做的功能点了会提示「测试未开放」",
                        "设置里加「更新日志」，每个版本点开都能看到改了什么",
                        "聊天背景可换：内置 8 种底色，也能从相册选一张图当背景（全局默认 + 单个会话各自设置）",
                        "聊天气泡可换肤：内置 7 套（经典绿、QQ 蓝、墨夜、蜜桃、青柠、极简方块、信纸）",
                        "支持导入气泡主题文件（.json）：改几个颜色值就能做自己的 QQ 风气泡皮肤，也能导出模板/导出主题",
                        "聊天记录真保留：新增会话内「聊天记录」页，可按全部/图片/语音/链接筛选并搜索文字",
                        "聊天记录可跨设备搬家：导出单个 .xingjie 备份（含图片、语音、链接文字），换设备导回来即可",
                        "修复「测试连接」404：接口路径从 /api/v1/openapi/chat 改为 /api/v1/chat，并做了两版路径兼容",
                        "AI 伴侣设置里补了更清楚的报错（401/403/404 分别提示怎么处理）"
                       ]),
        ChangelogEntry(version: "1.5", date: "2026-11-29", title: "图标",
                       items: [
                        "做了「气泡 + 金星」的 App 图标，已经编译进安装包",
                        "桌面图标不再是一张白图"
                       ]),
        ChangelogEntry(version: "1.4", date: "2026-11-28", title: "改名 星结",
                       items: [
                        "「微信风聊天」正式改名「星结」",
                        "界面里的「微信号」统一改成「星结号」",
                        "权限弹窗、关于页里的 App 名字同步改成星结",
                        "包名保持不变，覆盖安装不会丢聊天记录"
                       ]),
        ChangelogEntry(version: "1.3", date: "2026-11-27", title: "AI 伴侣",
                       items: [
                        "接入你自己部署的 AstrBot，置顶会话「小鱼」由它回复",
                        "走 SSE 流式输出，字一个个蹦出来",
                        "配置页可填服务器地址、API Key、身份 username、session_id",
                        "图片和语音在小鱼会话里暂时只提示「只支持文字」"
                       ]),
        ChangelogEntry(version: "1.2", date: "2026-11-26", title: "权限与相册",
                       items: [
                        "新增权限管理中心：相册、麦克风、相机的授权状态一目了然",
                        "首次选图会真弹系统授权框，授权后能读到真实相册照片",
                        "支持「仅选中的部分照片」模式",
                        "可以一键重置演示数据"
                       ]),
        ChangelogEntry(version: "1.1", date: "2026-11-25", title: "聊天能力",
                       items: [
                        "聊天支持发图片、拍照、发语音",
                        "朋友圈可以看图、点赞、发文字和图片",
                        "好友申请：能搜索、发送申请、同意/拒绝",
                        "会话可置顶、免打扰、清空记录、删除"
                       ]),
        ChangelogEntry(version: "1.0", date: "2026-11-24", title: "初版",
                       items: [
                        "仿微信的四个栏目：会话、通讯录、发现、我",
                        "文字聊天、会话列表、未读红点、时间分隔",
                        "本地保存数据，卸载前不会丢"
                       ])
    ]
}

struct ChangelogView: View {
    @State private var expanded: Set<String> = ["1.7"]

    var body: some View {
        List {
            Section {
                ForEach(Changelog.entries) { entry in
                    DisclosureGroup(isExpanded: Binding(
                        get: { expanded.contains(entry.version) },
                        set: { isOpen in
                            if isOpen { expanded.insert(entry.version) } else { expanded.remove(entry.version) }
                        }
                    )) {
                        ForEach(Array(entry.items.enumerated()), id: \.offset) { _, item in
                            HStack(alignment: .top, spacing: 8) {
                                Text("·")
                                    .foregroundStyle(.secondary)
                                Text(item)
                                    .font(.system(size: 13))
                                    .foregroundStyle(.secondary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            .padding(.vertical, 1)
                        }
                    } label: {
                        VStack(alignment: .leading, spacing: 4) {
                            HStack(spacing: 8) {
                                Text("v\(entry.version)")
                                    .font(.system(size: 15, weight: .semibold))
                                Text(entry.title)
                                    .font(.system(size: 13))
                                    .foregroundStyle(.secondary)
                            }
                            Text(entry.date)
                                .font(.system(size: 11.5))
                                .foregroundStyle(.tertiary)
                        }
                    }
                    .listRowBackground(Color.weChatCard)
                }
            } header: {
                Text("版本记录")
            } footer: {
                Text("点一行展开，能看到这个版本具体修了什么、加了什么。")
            }
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        .background(Color.weChatBackground)
        .navigationTitle("更新日志")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { expanded.insert("1.8") }
    }
}


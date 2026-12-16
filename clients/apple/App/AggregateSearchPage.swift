import ParkCore
import SwiftUI
#if os(iOS)
import UIKit
#else
import AppKit
#endif

@MainActor final class ParkSearchInputActions: ObservableObject {
  var finishComposition: (() -> Void)?
  var replaceText: ((String) -> Void)?
}

// Native text controls expose marked text before it becomes a search query.
#if os(iOS)
@MainActor final class ParkSearchField: UITextField {
  var attached: (() -> Void)?

  override func didMoveToWindow() {
    super.didMoveToWindow()
    if window != nil { attached?() }
  }
}

@MainActor struct ParkSearchInput: UIViewRepresentable {
  let title: String
  let identifier: String
  @Binding var text: String
  @Binding var focused: Bool
  @Binding var composing: Bool
  let actions: ParkSearchInputActions
  let submit: () -> Void

  func makeCoordinator() -> Coordinator { Coordinator(self) }

  func makeUIView(context: Context) -> UITextField {
    let field = ParkSearchField()
    field.returnKeyType = .search
    field.adjustsFontForContentSizeCategory = true
    field.font = .preferredFont(forTextStyle: .body)
    field.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
    field.accessibilityIdentifier = identifier
    field.delegate = context.coordinator
    field.addTarget(context.coordinator, action: #selector(Coordinator.changed(_:)), for: .editingChanged)
    let coordinator = context.coordinator
    actions.finishComposition = { [weak field, weak coordinator] in
      guard let field else { return }
      coordinator?.finishComposition(field)
    }
    actions.replaceText = { [weak field, weak coordinator] text in
      guard let field else { return }
      coordinator?.replaceText(text, in: field)
    }
    field.attached = { [weak field, weak coordinator] in
      guard let field else { return }
      coordinator?.syncFocus(field)
    }
    return field
  }

  func updateUIView(_ field: UITextField, context: Context) {
    context.coordinator.parent = self
    field.placeholder = title
    field.accessibilityLabel = title
    if field.markedTextRange == nil, field.text != text { field.text = text }
    if focused != field.isFirstResponder {
      context.coordinator.syncFocus(field)
    }
  }

  @MainActor final class Coordinator: NSObject, UITextFieldDelegate {
    var parent: ParkSearchInput
    private var replacingText = false
    init(_ parent: ParkSearchInput) { self.parent = parent }

    func syncFocus(_ field: UITextField) {
      DispatchQueue.main.async { [weak field, weak self] in
        guard let field, let self, field.window != nil, field.isFirstResponder != self.parent.focused else { return }
        if self.parent.focused { field.becomeFirstResponder() }
        else { field.resignFirstResponder() }
      }
    }

    func finishComposition(_ field: UITextField) {
      field.unmarkText()
      changed(field)
    }

    func replaceText(_ text: String, in field: UITextField) {
      replacingText = true
      defer { replacingText = false }
      field.unmarkText()
      field.text = text
    }

    @objc func changed(_ field: UITextField) {
      guard !replacingText else { return }
      parent.composing = field.markedTextRange != nil
      parent.text = field.text ?? ""
    }

    func textFieldDidBeginEditing(_ field: UITextField) { parent.focused = true }
    func textFieldDidEndEditing(_ field: UITextField) {
      parent.focused = false
      finishComposition(field)
    }
    func textFieldShouldReturn(_ field: UITextField) -> Bool {
      guard field.markedTextRange == nil else { return false }
      changed(field)
      parent.submit()
      return false
    }
  }
}
#else
@MainActor final class ParkSearchField: NSTextField {
  var attached: (() -> Void)?
  var focusChanged: (() -> Void)?

  override func becomeFirstResponder() -> Bool {
    let accepted = super.becomeFirstResponder()
    if accepted { focusChanged?() }
    return accepted
  }

  override func resignFirstResponder() -> Bool {
    let accepted = super.resignFirstResponder()
    if accepted { focusChanged?() }
    return accepted
  }

  override func viewDidMoveToWindow() {
    super.viewDidMoveToWindow()
    if window != nil { attached?() }
  }
}

@MainActor struct ParkSearchInput: NSViewRepresentable {
  let title: String
  let identifier: String
  @Binding var text: String
  @Binding var focused: Bool
  @Binding var composing: Bool
  let actions: ParkSearchInputActions
  let submit: () -> Void

  func makeCoordinator() -> Coordinator { Coordinator(self) }
  func makeNSView(context: Context) -> NSTextField {
    let field = ParkSearchField()
    field.isBordered = false
    field.drawsBackground = false
    field.lineBreakMode = .byTruncatingTail
    field.setAccessibilityIdentifier(identifier)
    field.delegate = context.coordinator
    let coordinator = context.coordinator
    field.focusChanged = { [weak field, weak coordinator] in
      guard let field else { return }
      coordinator?.syncNativeFocus(field)
    }
    actions.finishComposition = { [weak field, weak coordinator] in
      guard let field else { return }
      coordinator?.finishComposition(field)
    }
    actions.replaceText = { [weak field, weak coordinator] text in
      guard let field else { return }
      coordinator?.replaceText(text, in: field)
    }
    field.attached = { [weak field, weak coordinator] in
      guard let field, let coordinator, coordinator.parent.focused else { return }
      coordinator.syncFocus(field)
    }
    return field
  }

  func updateNSView(_ field: NSTextField, context: Context) {
    context.coordinator.parent = self
    field.placeholderString = title
    field.setAccessibilityLabel(title)
    let editor = field.currentEditor() as? NSTextView
    if editor?.hasMarkedText() != true, (editor?.string ?? field.stringValue) != text {
      context.coordinator.replaceText(text, in: field)
    }
    if focused != context.coordinator.lastRequestedFocus {
      context.coordinator.lastRequestedFocus = focused
      context.coordinator.syncFocus(field)
    }
  }

  @MainActor final class Coordinator: NSObject, NSTextFieldDelegate {
    var parent: ParkSearchInput
    var lastRequestedFocus: Bool
    private var replacingText = false
    init(_ parent: ParkSearchInput) {
      self.parent = parent
      self.lastRequestedFocus = parent.focused
    }

    func syncFocus(_ field: NSTextField) {
      DispatchQueue.main.async { [weak field, weak self] in
        guard let field, let self, let window = field.window,
              self.hasFocus(field, in: window) != self.parent.focused else { return }
        window.makeFirstResponder(self.parent.focused ? field : nil)
      }
    }

    private func hasFocus(_ field: NSTextField, in window: NSWindow) -> Bool {
      guard let responder = window.firstResponder else { return false }
      return responder === field || responder === field.currentEditor()
    }

    func syncNativeFocus(_ field: NSTextField, endingEditing: Bool = false) {
      DispatchQueue.main.async { [weak field, weak self] in
        guard let field, let self, let window = field.window else { return }
        let focused = self.hasFocus(field, in: window)
        // A field editor handoff can deliver end-editing while focus is still here.
        guard !endingEditing || !focused else { return }
        self.lastRequestedFocus = focused
        if self.parent.focused != focused { self.parent.focused = focused }
        if endingEditing { self.finishComposition(field) }
      }
    }

    func finishComposition(_ field: NSTextField) {
      let editor = field.currentEditor() as? NSTextView
      editor?.unmarkText()
      parent.composing = false
      parent.text = editor?.string ?? field.stringValue
    }

    func replaceText(_ text: String, in field: NSTextField) {
      replacingText = true
      defer { replacingText = false }
      let editor = field.currentEditor() as? NSTextView
      editor?.unmarkText()
      field.stringValue = text
      editor?.string = text
      editor?.setSelectedRange(NSRange(location: text.utf16.count, length: 0))
    }

    func controlTextDidBeginEditing(_ notification: Notification) { parent.focused = true }
    func controlTextDidChange(_ notification: Notification) {
      guard !replacingText, let field = notification.object as? NSTextField else { return }
      let editor = field.currentEditor() as? NSTextView
      parent.composing = editor?.hasMarkedText() == true
      parent.text = editor?.string ?? field.stringValue
    }
    func controlTextDidEndEditing(_ notification: Notification) {
      guard let field = notification.object as? NSTextField else { return }
      syncNativeFocus(field, endingEditing: true)
    }
    func control(_ control: NSControl, textView: NSTextView, doCommandBy command: Selector) -> Bool {
      guard command == #selector(NSResponder.insertNewline(_:)), !textView.hasMarkedText() else { return false }
      parent.composing = false
      parent.text = textView.string
      parent.submit()
      return true
    }
  }
}
#endif

@MainActor struct AggregateSearchPage: View {
  let session: ProgressSession
  let locale: String
  let incognito: Bool
  let tr: (String) -> String
  let back: () -> Void
  var initialKeyword = ""
  var category: String? = nil
  var preferred: String? = nil
  var metadataOnly = false
  @Environment(\.colorScheme) private var scheme
  @Environment(\.dataSavingMode) private var savingMode
  @State private var history: [String] = []
  @State private var historyError = false
  @State private var historyEpoch=UUID()
  @State private var initialConsumed=false
  @State private var selectedDomain = ""
  @State private var availableDomains: [String] = []
  private var domain: String? { category ?? (selectedDomain.isEmpty ? nil : selectedDomain) }
  private var historyScope: [String] { domain.map { ["domain",$0] } ?? ["all"] }

  @State private var scope: SearchScope?
  @State private var query = ""
  @State private var term = ""
  @State private var revision = 0
  @State private var reload = 0
  @State private var active: AggregateSearch?
  @State private var rows: [SiteSearchSection] = []
  @State private var group: String?
  @State private var selected: (site: InstalledSite, item: SiteWork)?
  @State private var suggestedRoute:(site:InstalledSite,word:String)?
  private struct WorkChoice:Identifiable{
    let site:InstalledSite
    let work:String
    var id:[String]{[site.key,work]}
  }
  @State private var direct:WorkChoice?
  @State private var choices:[WorkChoice]=[]
  @State private var choicesFor:[String]=[]
  @State private var referenceError=false
  private var referenceKey:[String]{
    let word=query.trimmingCharacters(in:.whitespacesAndNewlines)
    guard !metadataOnly,!word.isEmpty,group==nil,direct==nil,suggestedRoute==nil,selected==nil else{return []}
    return [word,domain ?? "",locale]
  }
  @State private var suggestions:[String:[SiteQuerySuggestion]]=[:]
  @State private var suggestionsFor:[String]=[]
  @State private var queryFocused = false
  @State private var queryComposing = false
  @StateObject private var queryInput = ParkSearchInputActions()
  private var suggestionSites:[InstalledSite]{
    guard let scope,!metadataOnly else{return []}
    return scope.sites.filter{$0.searchSuggestions && !scope.excluded.contains($0.key)}
  }
  private var suggestionKey:[String]{
    guard queryFocused,!queryComposing,suggestedRoute==nil,selected==nil,group==nil else{return []}
    let word=query.trimmingCharacters(in:.whitespacesAndNewlines)
    guard !word.isEmpty else{return []}
    return [word,locale]+suggestionSites.map(\.key)
  }
  @State private var choosing = false
  @State private var excluded = Set<String>()
  @State private var saving = false
  @State private var revealBlocked=false
  @State private var hidePreviews=false
  @State private var translatePrompt=false
  @State private var translatedWords:[String]=[]
  @State private var confirmReveal=false
  @State private var status: String?

  @ViewBuilder private func result(_ site: InstalledSite, item: SiteWork) -> some View {
    if metadataOnly ? site.metadataDetail : site.detail {
      Button { selected = (site, item) } label: {
        HStack(spacing: 12) {
          if !metadataOnly, savingMode.showsHomeFeeds, let address = item.cover, !address.isEmpty {
            let aspect = ParkAspect.defaultAspect(mediaType: site.mediaType, category: site.category)
            ParkCoverImage(session: session, source: site.key, address: address, aspect: aspect,
                           coverBlurred: item.coverBlurred == true, duration: item.duration, fillsFrame: true)
              .frame(width: aspect > 1 ? 128 : 64)
          }
          VStack(alignment: .leading, spacing: 6) {
            Text(item.title).font(.subheadline.weight(.semibold)).lineLimit(3)
            let parts = ParkWorkMetadata.items(for: item, mediaType: site.mediaType, tr: tr)
            if !parts.isEmpty { Text(parts.joined(separator: " · ")).font(.caption).foregroundStyle(.secondary) }
          }
        }.multilineTextAlignment(.leading).frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle())
      }.buttonStyle(.plain)
    } else { Text(item.title) }
  }

  var body: some View {
    Group {
      if let direct,let library=InstalledSources.library {
        SiteDetails(session:session,library:library,site:direct.site,workId:direct.work,preview:nil,locale:locale,incognito:incognito,tr:tr){self.direct=nil}
      }else if let target=suggestedRoute,let library=InstalledSources.library {
        SourceResults(session:session,library:library,site:target.site,locale:locale,incognito:incognito,tr:tr,
                      startingTag:DetailSearchTag(name:target.word),close:{suggestedRoute=nil})
          .id([target.site.key,target.word])
      }else if let selected, let library = InstalledSources.library {
        if metadataOnly {
          ReferenceDetailPage(session: session, library: library, site: selected.site, id: selected.item.id, locale:locale,incognito:incognito,domain:domain,tr: tr) { self.selected = nil }
        } else { SiteDetails(session: session, library: library, site: selected.site, workId: selected.item.id,
                    preview: selected.item.listingPreview(for: selected.site.key), locale: locale, incognito: incognito, tr: tr) {
          self.selected = nil
        } }
      } else {
        VStack(alignment: .leading) {
          HStack(spacing: 6) {
            ParkBackButton(tr: tr) {
              if group != nil { group = nil } else { back() }
            }
            if let group, let row = rows.first(where: { $0.id == group }) {
              ParkSiteAvatar(name: row.site.name ?? row.id, brandColor: row.site.brandColor, size: 32, circular: true)
              Text(row.site.directoryName(tr)).font(.title3.bold()).lineLimit(1).padding(.leading, 8)
              Spacer()
            } else {
              HStack(spacing: 4) {
                ParkSearchInput(title: tr("搜索"), identifier: "aggregate-keyword", text: $query,
                                focused: $queryFocused, composing: $queryComposing, actions: queryInput, submit: { submit() })
                  .padding(.leading, 12)
                if metadataOnly && (!query.isEmpty || !term.isEmpty) {
                  Button {replaceQuery("");term="";group=nil;rows=[];initialConsumed=true;revision+=1} label: {
                    Image(systemName: "xmark.circle.fill").frame(width: 44, height: 44)
                  }.accessibilityLabel(tr("清空")).accessibilityIdentifier("reference-clear-search")
                }
                Button {
                  queryInput.finishComposition?()
                  submit()
                } label: {
                  Image(systemName: "magnifyingglass").font(.title3).frame(width: 44, height: 44)
                }.accessibilityLabel(tr("搜索")).accessibilityIdentifier("aggregate-submit").disabled(scope == nil)
              }.frame(minHeight: 46)
                .background(ParkPalette.surfaceLow(scheme), in: RoundedRectangle(cornerRadius: 15))
                .overlay(RoundedRectangle(cornerRadius: 15).stroke(ParkPalette.outlineVariant(scheme)))
              if category == nil {
                Button { excluded = scope?.excluded ?? []; choosing = true } label: {
                  Image(systemName: "square.grid.2x2").font(.title3).frame(width: 44, height: 44)
                }.accessibilityLabel(tr("站点")).disabled(scope == nil)
              }
            }
          }.buttonStyle(.plain).padding(.horizontal, 8).padding(.vertical, 6)
          if group == nil && !metadataOnly {
            HStack {
              if #available(iOS 16.0, macOS 13.0, *) {
                PasteButton(payloadType: String.self) { values in
                  guard let text = values.first?.trimmingCharacters(in: .whitespacesAndNewlines), !text.isEmpty else { return }
                  replaceQuery(text)
                  submit()
                }.disabled(scope == nil)
              }
              if category == nil && !availableDomains.isEmpty {
                Picker(tr("内容分类"), selection: $selectedDomain) {
                  Text(tr("全部分类")).tag("")
                  ForEach(availableDomains,id: \.self) { value in Text(tr(appleCategoryOptions.first { $0.id == value }?.label ?? value)).tag(value) }
                }
                .pickerStyle(.menu)
                .accessibilityIdentifier("aggregate-domain")
                .onChange(of: selectedDomain) { _ in
                  scope = nil
                  active=nil;revealBlocked=false;hidePreviews=false
                  rows = []
                  term = ""
                  replaceQuery("")
                  history = []
                  revision += 1
                  reload += 1
                }
              }
            }.padding(.horizontal)
          }
          if historyError && !incognito {
            HStack {Text(tr("保存失败，请重试"));Button(tr("重试")){editHistory(.read)}}.padding(.horizontal)
          }
          if !metadataOnly,scope != nil {
            HStack{
            Menu(tr("筛选")){
              Button(tr(revealBlocked ? "隐藏被过滤内容":"显示被过滤内容")){
                if revealBlocked {setReveal(false)}else{confirmReveal=true}
              }
              Button(tr(hidePreviews ? "显示预览内容":"隐藏预览内容")){hidePreviews.toggle()}
            }.accessibilityIdentifier("aggregate-result-visibility")
            if group==nil {
              Button(tr("多语言搜索")){queryFocused=false;translatePrompt=true}
                .disabled(query.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty)
            }
            }.font(.subheadline.weight(.semibold)).padding(.horizontal)
          }
          if let status {
            Text(tr(status)).padding(.horizontal)
            if scope == nil { Button(tr("重试")) { reload += 1 } }
            else if referenceError{Button(tr("重试")){statusReset();revision+=1}}
          } else if scope == nil { ProgressView() }
          ParkList {
            if !referenceKey.isEmpty,choicesFor==referenceKey,!choices.isEmpty {
              Section(header:Text(tr("选择作品"))){
                ForEach(choices){hit in Button((hit.site.name ?? hit.site.key)+"  "+hit.work){queryFocused=false;direct=hit}}
              }
            }
            if !suggestionKey.isEmpty && suggestionsFor==suggestionKey {
              ForEach(suggestionSites){source in
                if let words=suggestions[source.key],!words.isEmpty{
                  Section(header:Text(source.name ?? source.key)){
                    ForEach(words,id:\.keyword){suggestion in
                      Button {
                        queryFocused=false;suggestions=[:];suggestedRoute=(source,suggestion.keyword)
                      } label: {
                        VStack(alignment:.leading){Text(suggestion.label);if !suggestion.subtitle.isEmpty {Text(suggestion.subtitle).font(.caption).foregroundStyle(.secondary)}}
                      }
                    }
                  }
                }
              }
            }
            if group == nil && !incognito && !metadataOnly && query.isEmpty && !history.isEmpty {
              Section(header: Text(tr("搜索历史"))) {
                ForEach(history,id: \.self) { word in
                  HStack {
                    Button(word) { replaceQuery(word); submit() }
                    Spacer()
                    Button(role: .destructive) { editHistory(.remove(term: word)) } label: {
                      Image(systemName: "trash").accessibilityLabel(tr("删除") + " " + word)
                    }
                  }.buttonStyle(.borderless)
                }
                Button(tr("清空"),role: .destructive) { editHistory(.clear) }
              }
            }
            ForEach(rows.filter { group == nil || $0.id == group }) { row in
              Section(header: Text(row.site.name ?? row.site.key)) {
                let visible=row.items.filter{!hidePreviews || !$0.onlyPreviews}
                ForEach(visible) { item in
                  result(row.site, item: item)
                }
                if row.busy { ProgressView() }
                else if let error = row.error {
                  Text(tr(siteMessage(error)))
                  Button(tr("重试")) { Task { await active?.more(site: row.id) } }
                } else if row.hasNext && group == nil && rows.count > 1 {
                  Button(tr("查看全部结果")) { group = row.id }
                    .accessibilityHint(row.site.name ?? row.id)
                    .accessibilityIdentifier("results:" + row.id)
                } else if row.hasNext {
                  Button(tr("加载更多")) { Task { await active?.more(site: row.id) } }
                } else if visible.isEmpty { Text(tr("暂无内容")) }
              }
            }
            if scope != nil && !term.isEmpty && rows.isEmpty { Text(tr("暂无内容")) }
          }.listStyle(.plain)
        }.foregroundColor(ParkPalette.onSurface(scheme))
         .background(ParkPalette.surface(scheme).ignoresSafeArea())
      }
    }.task(id:referenceKey){
      let key=referenceKey;choices=[];choicesFor=[]
      guard let word=key.first,let lib=InstalledSources.library else{return}
      do{
        let matches=try await session.recognizedSearchWorks(lib,keyword:word,category:domain,linksOnly:false)
        try Task.checkCancellation();guard key==referenceKey else{return}
        choices=matches.map{WorkChoice(site:$0.0,work:$0.1)};choicesFor=key
      }catch{}
    }.task(id:suggestionKey){
      let key=suggestionKey;suggestions=[:];suggestionsFor=key
      guard key.count>2,let library=InstalledSources.library,let word=key.first else{return}
      do{try await Task.sleep(nanoseconds:300_000_000)}catch{return}
      let sites=suggestionSites
      // At most four active suggestion requests. One failing site does not remove another's rows.
      for i in stride(from:0,to:sites.count,by:4){
        await withTaskGroup(of:(String,[SiteQuerySuggestion]).self){g in
          for source in sites[i..<min(i+4,sites.count)]{
            g.addTask{[session,locale] in
              let value=(try? await session.querySuggestions(library,site:source,keyword:word,locale:locale)) ?? []
              return (source.key,value)
            }
          }
          for await (source,value) in g{
            guard !Task.isCancelled,key==suggestionKey else{g.cancelAll();return}
            suggestions[source]=value
          }
        }
        if Task.isCancelled || key != suggestionKey{return}
      }
    }.onChange(of:incognito){_ in
      historyEpoch=UUID();history=[];historyError=false;initialConsumed=true
      queryFocused=false;suggestions=[:];suggestedRoute=nil;selected=nil
      choices=[];choicesFor=[];direct=nil
      translatedWords=[];translatePrompt=false
      revealBlocked=false;hidePreviews=false
      replaceQuery("");term="";rows=[];group=nil;revision+=1;reload+=1
    }.task(id: reload) {
      do {
        guard let library = InstalledSources.library else { throw SiteReadError.malformed }
        if category == nil && !metadataOnly {
          let all = try await session.searchScope(library, preferred: preferred)
          try Task.checkCancellation()
          let available = Set(all.sites.compactMap(\.category))
          let known = appleCategoryOptions.map(\.id)
          availableDomains = known.filter(available.contains) + available.subtracting(known).sorted()
        }
        let next = try await session.searchScope(library, category: domain, preferred: preferred, metadataOnly: metadataOnly)
        try Task.checkCancellation()
        scope = next
        if !metadataOnly && !incognito {
          let key=historyScope, stamp=historyEpoch
          do {
            let saved=try await session.searchHistory(key)
            try Task.checkCancellation()
            if stamp==historyEpoch && key==historyScope {history=saved;historyError=false}
          }catch {
            try Task.checkCancellation()
            if stamp==historyEpoch && key==historyScope {historyError=true}
          }
        }
        if !initialConsumed && !initialKeyword.isEmpty && term.isEmpty { initialConsumed=true;replaceQuery(initialKeyword); submit() }
        status = nil
      } catch { if !Task.isCancelled { status = "站点加载失败，请重试" } }
    }.task(id: revision) {
      guard let library = InstalledSources.library, let scope, !term.isEmpty else { return }
      if translatedWords.isEmpty && !metadataOnly {
        let word=term,key=referenceKey
        // Pure manifest lookup happens before an ordinary search can transmit a recognized work URL.
        do {
          let matches=try await session.recognizedSearchWorks(library,keyword:word,category:domain,linksOnly:true)
          try Task.checkCancellation();guard term==word else{return}
          if !matches.isEmpty{
            active=nil;rows=[];term=""
            let found=matches.map{WorkChoice(site:$0.0,work:$0.1)}
            if found.count==1{direct=found[0]}else{choices=found;choicesFor=key}
            return
          }
        }catch {if !Task.isCancelled{referenceError=true;status="站点加载失败，请重试"};return}
      }
      let batch = AggregateSearch(session: session, library: library, keyword: term, scope: scope,revealBlocked:revealBlocked && !metadataOnly,translatedKeywords:translatedWords)
      active = batch
      await batch.start()
      for await snapshot in batch.updates {
        guard !Task.isCancelled, active === batch else { break }
        rows = snapshot
      }
      await batch.close()
      if active === batch { active = nil }
    }
    .alert(tr("内容已屏蔽"),isPresented:$confirmReveal){
      Button(tr("取消"),role:.cancel){};Button(tr("继续")){setReveal(true)}
    }
    .parkSheet(isPresented: $choosing) {
      VStack(alignment: .leading) {
        ParkPageHeader(title: tr("站点"), tr: tr, back: { choosing = false })
        ParkList(scope?.sites ?? []) { site in
          Toggle(site.name ?? site.key, isOn: Binding(get: { !excluded.contains(site.key) }, set: { include in
            if include { excluded.remove(site.key) } else { excluded.insert(site.key) }
          }))
        }
        if let status { Text(tr(status)) }
        Button(tr("应用")) {
          guard !saving else { return }
          saving = true
          Task {
            defer { saving = false }
            do {
              guard let library = InstalledSources.library else { throw SiteReadError.malformed }
              try await session.setSearchExcluded(excluded)
              scope = try await session.searchScope(library,category: domain,preferred: preferred,metadataOnly: metadataOnly)
              status = nil
              choosing = false
              rows = []
              revision += 1
            } catch { status = "保存失败，请重试" }
          }
        }.buttonStyle(ParkPrimaryButtonStyle()).padding(ParkGap.page)
      }.disabled(saving).interactiveDismissDisabled(saving)
    }
    .parkSheet(isPresented:$translatePrompt){
      SearchTranslationPanel(session:session,library:InstalledSources.library,original:query.trimmingCharacters(in:.whitespacesAndNewlines),tr:tr,
                             close:{translatePrompt=false},accepted:{words in translatePrompt=false;submit(translations:words)})
    }
  }

  private func setReveal(_ flag:Bool){
    guard revealBlocked != flag else{return}
    revealBlocked=flag;active=nil;rows=[];revision+=1
  }

  private func editHistory(_ edit: KeywordHistoryEdit) {
    guard !incognito && !metadataOnly else{return}
    let key=historyScope, stamp=historyEpoch
    Task {
      do {
        let saved = try await session.searchHistory(key,edit: edit)
        if stamp==historyEpoch && key == historyScope { history = saved; historyError = false }
      } catch { if stamp==historyEpoch && key == historyScope { historyError = true } }
    }
  }

  private func replaceQuery(_ text: String) {
    queryInput.replaceText?(text)
    queryComposing = false
    query = text
  }

  private func submit(translations:[String]=[]) {
    guard !queryComposing else { return }
    guard scope != nil else { return }
    statusReset();active=nil
    translatedWords=translations
    queryFocused=false;suggestions=[:]
    group = nil
    term = query.trimmingCharacters(in: .whitespacesAndNewlines)
    if !metadataOnly && !incognito && !term.isEmpty { editHistory(.remember(term: term)) }
    rows = []
    revision += 1
  }
  private func statusReset(){if referenceError{referenceError=false;status=nil}}
}

@MainActor struct SearchTranslationPanel:View {
  let session:ProgressSession
  let library:SourceLibrary?
  let original:String?
  let tr:(String)->String
  let close:()->Void
  let accepted:([String])->Void
  private let languages=[("zh-CN","简体中文"),("zh-TW","繁體中文"),("en","English"),("ja","日本語"),("ko","한국어"),("es","Español"),("ru","Русский"),("ar","العربية")]
  @State private var selected=Set<String>()
  @State private var ready=false
  @State private var error:String?
  @State private var loadID=0
  @State private var operation:Task<Void,Never>?
  @State private var generation=UUID()
  var body:some View {
    VStack(alignment:.leading){
      ParkPageHeader(title: tr(original == nil ? "目标语言" : "多语言搜索"), tr: tr, back: { cancel(); close() })
      if let original{
        Text(original).textSelection(.enabled)
        Text(tr("将关键词翻译为所选语言，同时搜索原词和译词并合并结果。")).font(.caption)
        Text(tr("翻译时，所选标题、简介、标签、评论、正文、字幕、弹幕及搜索词会发送给 Google 翻译。已命中当前语言词包的内容不发送；账号凭据、Cookie 和阅读记录不作为翻译数据发送。")).font(.caption).foregroundStyle(.secondary)
      }
      if ready {
        ParkList{
          ForEach(languages.indices,id:\.self){i in
            let opt=languages[i]
            Toggle(opt.1,isOn:Binding(get:{selected.contains(opt.0)},set:{on in if on{selected.insert(opt.0)}else{selected.remove(opt.0)}}))
          }
        }.disabled(operation != nil)
        if let error {Text(tr(error)).foregroundStyle(.secondary)}
        Button(tr(original==nil ? "保存":"多语言搜索")){apply()}
          .buttonStyle(ParkPrimaryButtonStyle())
          .disabled(operation != nil || (original != nil && (selected.isEmpty || original?.isEmpty==true || library==nil)))
        if operation != nil {ProgressView()}
      }else if let error { Text(tr(error));Button(tr("重试")){self.error=nil;loadID+=1} }
      else{ProgressView()}
    }.padding().task(id:loadID){
      do{let words=try await session.searchTranslationTargets();try Task.checkCancellation();selected=Set(words);ready=true}
      catch{if !Task.isCancelled{self.error="保存失败，请重试"}}
    }.onDisappear{cancel()}
  }
  private func cancel(){generation=UUID();operation?.cancel();operation=nil}
  private func apply(){
    guard ready,operation==nil else{return}
    let targets=languages.map{$0.0}.filter(selected.contains)
    let ticket=UUID();generation=ticket;error=nil
    operation=Task{
      defer{if ticket==generation{operation=nil}}
      do{
        try await session.setSearchTranslationTargets(targets);try Task.checkCancellation()
        guard let original else{close();return}
        guard let library else{throw SiteReadError.malformed}
        var words:[String]=[]
        // A failed language does not discard other translations. Scope stays inside this sheet.
        for target in targets{
          try Task.checkCancellation()
          if let result=try? await session.translateTag(original,locale:target,library:library){
            let word=result.trimmingCharacters(in:.whitespacesAndNewlines)
            if !word.isEmpty{words.append(word)}
          }
        }
        try Task.checkCancellation()
        guard !words.isEmpty else{throw SiteReadError.malformed}
        var seen=Set([original.lowercased()])
        let unique=words.filter{seen.insert($0.lowercased()).inserted}
        if ticket==generation{accepted(unique)}
      }catch{if !Task.isCancelled,ticket==generation{self.error=original==nil ? "保存失败，请重试":"翻译失败，请重试"}}
    }
  }
}

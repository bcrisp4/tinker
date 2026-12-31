public enum SessionNaming {
  // Branches can become public. Keep names short and omit obvious pasted values.
  public static func title(_ prompt: String) -> String {
    var phrase: [String] = []
    for word in prompt.split(whereSeparator: \.isWhitespace) {
      if word.contains("=") || word.contains("/") || word.contains("@") || word.hasPrefix("`")
        || word.count > 32
      {
        continue
      }
      let end = word.last.map { ".!?;:".contains($0) } ?? false
      guard let first = word.firstIndex(where: { $0.isLetter || $0.isNumber }),
        let last = word.lastIndex(where: { $0.isLetter || $0.isNumber })
      else { continue }
      let clean = String(word[first...last])
      if phrase.isEmpty
        && ["could", "would", "can", "you", "please", "now", "let's"].contains(clean.lowercased())
      {
        continue
      }
      if (phrase + [clean]).joined(separator: " ").count > 54 { break }
      phrase.append(clean)
      if end || phrase.count == 8 { break }
    }
    return capitalised(phrase.joined(separator: " "))
  }

  private static func capitalised(_ text: String) -> String {
    guard let first = text.first else { return "New chat" }
    return first.uppercased() + text.dropFirst()
  }

  public static func branch(title: String, prefix: String, existing: [String]) -> String {
    let stem = prefix + Workspace.slug(title)
    let names = Set(existing.map { $0.lowercased() })
    var candidate = stem
    var number = 2
    while names.contains(candidate.lowercased()) {
      candidate = stem + "-\(number)"
      number += 1
    }
    return candidate
  }

  public static func suggestion(for chat: Conversation, current: String) -> String {
    guard let last = chat.turns.last else { return current }
    let latest = title(last.prompt)
    if latest != current { return latest }
    let words = latest.split(separator: " ")
    if words.count > 2 {
      return capitalised(words.dropFirst().joined(separator: " "))
    }
    return latest + " discussion"
  }
}

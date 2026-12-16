import SwiftUI
import CoreLocation

final class LocationManager: NSObject, ObservableObject, CLLocationManagerDelegate {
  @Published var coordinate: CLLocationCoordinate2D?
  @Published var denied = false
  private let manager = CLLocationManager()
  override init() { super.init(); manager.delegate = self }
  /// Location is requested only when the user taps "الأقرب إليّ"; never stored or sent.
  func requestOnce() {
    switch manager.authorizationStatus {
    case .denied, .restricted: denied = true
    case .notDetermined: manager.requestWhenInUseAuthorization()
    default: manager.requestLocation()
    }
  }
  func locationManagerDidChangeAuthorization(_ m: CLLocationManager) {
    if m.authorizationStatus == .authorizedWhenInUse || m.authorizationStatus == .authorizedAlways {
      m.requestLocation()
    } else if m.authorizationStatus == .denied { denied = true }
  }
  func locationManager(_ m: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
    coordinate = locations.last?.coordinate
  }
  func locationManager(_ m: CLLocationManager, didFailWithError error: Error) { denied = true }
}

struct ContentView: View {
  @State private var places: [Place] = PlaceStore.load()
  @State private var category = "الكل"
  @State private var halalOnly = false
  @State private var query = ""
  @StateObject private var location = LocationManager()
  @State private var bannerIndex = 0
  @State private var prayerText: String?
  @State private var currencyText: String?

  var categories: [String] { ["الكل"] + Array(Set(places.map(\.typeAr))).sorted() }
  var filtered: [Place] {
    var list = places.filter {
      (category == "الكل" || $0.typeAr == category)
      && (!halalOnly || $0.isHalal)
      && (query.isEmpty || $0.title.localizedCaseInsensitiveContains(query)
          || ($0.nameEn ?? "").localizedCaseInsensitiveContains(query)
          || $0.tags.contains { $0.localizedCaseInsensitiveContains(query) })
    }
    if let c = location.coordinate {
      list.sort { ($0.distanceKm(from: c) ?? .infinity) < ($1.distanceKm(from: c) ?? .infinity) }
    }
    return list
  }

  var body: some View {
    TabView {
      NavigationStack {
        ScrollView {
          VStack(alignment: .leading, spacing: 14) {
            Text("BKK Souq").font(.largeTitle.bold())
            Text("دليلك العربي إلى بانكوك").foregroundStyle(.secondary)
            adBanner
            nowStrip
            Button {
              location.requestOnce()
            } label: {
              Label(location.coordinate == nil ? "موقعي — الأقرب إليّ" : "مرتبة حسب الأقرب إليك",
                    systemImage: "location.fill")
                .frame(maxWidth: .infinity).padding(.vertical, 10)
            }.buttonStyle(.borderedProminent)
            if location.denied {
              Text("الموقع غير متاح — فعّله من الإعدادات أو تصفح بدون ترتيب مسافة.")
                .font(.caption).foregroundStyle(.orange)
            }
            Text("نستخدم موقعك لترتيب الأقرب فقط، ولا نحفظه.").font(.caption2).foregroundStyle(.secondary)
            chips(categories, selection: $category)
            Toggle("حلال فقط (حسب بيانات الموقع)", isOn: $halalOnly)
            featuredSection
            Text("\(filtered.count) مكان").font(.caption).foregroundStyle(.secondary)
            LazyVStack(spacing: 12) {
              ForEach(filtered) { place in
                NavigationLink(value: place) {
                  PlaceCard(place: place,
                            distanceKm: location.coordinate.flatMap { place.distanceKm(from: $0) })
                }.buttonStyle(.plain)
              }
            }
            safrahCard
          }.padding()
        }
        .searchable(text: $query, prompt: "ابحث عن مكان أو مطعم")
        .navigationDestination(for: Place.self) { PlaceDetail(place: $0) }
        .task { await loadNow() }
      }.tabItem { Label("الدليل", systemImage: "map.fill") }

      NavigationStack {
        List {
          Section("محلات مميزة — عينة") {
            ForEach(featuredShops) { s in VStack(alignment: .leading) { Text(s.title).bold(); Text(s.subtitle).foregroundStyle(.secondary) } }
          }
          Section("منتجات مميزة — عينة") {
            ForEach(featuredProducts) { s in VStack(alignment: .leading) { Text(s.title).bold(); Text(s.subtitle).foregroundStyle(.secondary) } }
          }
          Text("عينات توضيحية لين تنضم محلات معتمدة.").font(.caption).foregroundStyle(.secondary)
        }.navigationTitle("المميزة")
      }.tabItem { Label("المميزة", systemImage: "star.fill") }
    }.tint(.teal)
  }

  var adBanner: some View {
    let banner = homeAdBanners[bannerIndex % homeAdBanners.count]
    return Link(destination: URL(string: banner.url)!) {
      VStack(alignment: .leading, spacing: 4) {
        Text("مساحة إعلانية · أعلن هنا").font(.caption2).foregroundStyle(.secondary)
        Text(banner.title).font(.headline)
        Text(banner.subtitle).font(.caption).foregroundStyle(.secondary)
      }.frame(maxWidth: .infinity, alignment: .leading).padding()
        .background(Color.teal.opacity(0.12)).clipShape(RoundedRectangle(cornerRadius: 16))
    }.buttonStyle(.plain)
      .onAppear {
        guard homeAdBanners.count > 1 else { return }
        Timer.scheduledTimer(withTimeInterval: 6, repeats: true) { _ in bannerIndex += 1 }
      }
  }

  var nowStrip: some View {
    HStack(spacing: 10) {
      if let prayerText { Label(prayerText, systemImage: "moon.stars.fill") }
      if let currencyText { Label(currencyText, systemImage: "banknote.fill") }
      if prayerText == nil && currencyText == nil {
        Text("بانكوك الآن…").foregroundStyle(.secondary)
      }
    }.font(.caption).padding(10)
      .background(Color(.secondarySystemBackground)).clipShape(RoundedRectangle(cornerRadius: 12))
  }

  var featuredSection: some View {
    VStack(alignment: .leading, spacing: 8) {
      Text("محلات ومنتجات مميزة — عينة").font(.headline)
      ScrollView(.horizontal, showsIndicators: false) {
        HStack(spacing: 10) {
          ForEach(featuredShops + featuredProducts) { s in
            VStack(alignment: .leading, spacing: 4) {
              Text(s.title).font(.subheadline.bold()); Text(s.subtitle).font(.caption).foregroundStyle(.secondary)
            }.padding(10).background(Color(.secondarySystemBackground)).clipShape(RoundedRectangle(cornerRadius: 12))
          }
        }
      }
    }
  }

  var safrahCard: some View {
    VStack(alignment: .leading, spacing: 8) {
      Text("رايح بانكوك من قطر؟").font(.headline)
      Text("سفرة ترتّب لك الفندق والجدول والسائق").foregroundStyle(.secondary)
      Link(destination: URL(string: "https://wa.me/\(safrahWhatsApp)?text=\("أبي أرتب رحلة بانكوك من قطر".addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? "")")!) {
        Label("كلّمنا واتساب", systemImage: "message.fill").frame(maxWidth: .infinity).padding(.vertical, 8)
      }.buttonStyle(.borderedProminent)
    }.padding().background(Color.green.opacity(0.1)).clipShape(RoundedRectangle(cornerRadius: 16))
  }

  func chips(_ items: [String], selection: Binding<String>) -> some View {
    ScrollView(.horizontal, showsIndicators: false) {
      HStack { ForEach(items, id: \.self) { item in
        Button(item) { selection.wrappedValue = item }
          .padding(.horizontal, 14).padding(.vertical, 8)
          .background(selection.wrappedValue == item ? Color.teal : Color.gray.opacity(0.15))
          .foregroundStyle(selection.wrappedValue == item ? .white : .primary)
          .clipShape(Capsule())
      } }
    }
  }

  /// Bangkok prayer times (Aladhan) + QAR→THB rate; each hides itself on failure, like the site.
  func loadNow() async {
    if let url = URL(string: "https://api.aladhan.com/v1/timingsByCity?city=Bangkok&country=Thailand&method=3"),
       let (data, _) = try? await URLSession.shared.data(from: url),
       let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
       let d = json["data"] as? [String: Any], let t = d["timings"] as? [String: String],
       let maghrib = t["Maghrib"] {
      prayerText = "مغرب بانكوك \(maghrib)"
    }
    if let url = URL(string: "https://open.er-api.com/v6/latest/QAR"),
       let (data, _) = try? await URLSession.shared.data(from: url),
       let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
       let rates = json["rates"] as? [String: Double], let thb = rates["THB"] {
      currencyText = String(format: "1 ريال = %.2f بات", thb)
    }
  }
}

struct PlaceCard: View {
  let place: Place; let distanceKm: Double?
  var body: some View {
    HStack(spacing: 12) {
      AsyncImage(url: place.imageURL.flatMap(URL.init(string:))) { img in
        img.resizable().scaledToFill()
      } placeholder: {
        ZStack { Color.teal.opacity(0.12); Image(systemName: "photo").foregroundStyle(.teal) }
      }.frame(width: 84, height: 84).clipShape(RoundedRectangle(cornerRadius: 14))
      VStack(alignment: .leading, spacing: 5) {
        Text(place.title).font(.headline).lineLimit(2)
        Text("\(place.typeAr) • \(place.districtAr ?? place.area ?? "بانكوك")")
          .font(.caption).foregroundStyle(.secondary)
        if place.isHalal { Text("حلال").font(.caption2.bold()).foregroundStyle(.green) }
        if place.imageURL == nil { Text("الصورة غير مكتملة").font(.caption2).foregroundStyle(.orange) }
        if let distanceKm {
          Text(distanceKm < 1 ? "\(Int(distanceKm * 1000)) م" : String(format: "%.1f كم", distanceKm))
            .font(.caption.bold()).foregroundStyle(.teal)
        }
      }
      Spacer()
    }.padding(10).background(Color(.secondarySystemBackground)).clipShape(RoundedRectangle(cornerRadius: 16))
  }
}

struct PlaceDetail: View {
  let place: Place
  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 16) {
        AsyncImage(url: place.imageURL.flatMap(URL.init(string:))) { img in
          img.resizable().scaledToFill()
        } placeholder: {
          ZStack { Color.teal.opacity(0.12); VStack { Image(systemName: "photo"); Text("الصورة غير مكتملة") } }
        }.frame(height: 240).frame(maxWidth: .infinity).clipped().clipShape(RoundedRectangle(cornerRadius: 18))
        Text(place.title).font(.title.bold())
        Text("\(place.typeAr)\(place.isHalal ? " • حلال" : "")").font(.headline).foregroundStyle(.teal)
        row("الوصف", place.description)
        row("وش تلقى", place.whatYouFind)
        row("يناسب", place.whoItSuits)
        row("العنوان", place.address)
        row("أقرب محطة", place.station)
        row("المواصلات", place.transport)
        if !place.hours.isEmpty {
          VStack(alignment: .leading, spacing: 4) {
            Text("ساعات العمل").font(.headline)
            ForEach(place.hours.sorted { $0.weekday < $1.weekday }, id: \.weekday) { h in
              Text(h.is_closed == true ? "يوم \(h.weekday): مغلق"
                   : "يوم \(h.weekday): \(h.open_time ?? "—") – \(h.close_time ?? "—")")
                .foregroundStyle(.secondary)
            }
          }
        } else { row("ساعات العمل", "غير مذكورة في بيانات الموقع") }
        HStack {
          if let m = place.mapsURL, let u = URL(string: m) { Link("الاتجاهات", destination: u) }
          else if let c = place.coordinate,
                  let u = URL(string: "https://maps.apple.com/?daddr=\(c.latitude),\(c.longitude)") {
            Link("الاتجاهات", destination: u)
          }
          if let w = place.website, let u = URL(string: w) { Link("الموقع", destination: u) }
          Link("واتساب سفرة", destination: URL(string: "https://wa.me/\(safrahWhatsApp)")!)
        }.buttonStyle(.borderedProminent)
        if let a = place.photoAttribution { Text(a).font(.caption2).foregroundStyle(.secondary) }
      }.padding()
    }.navigationTitle("تفاصيل المكان")
  }
  func row(_ t: String, _ v: String?) -> some View {
    VStack(alignment: .leading, spacing: 4) {
      Text(t).font(.headline); Text(v ?? "غير مذكور").foregroundStyle(.secondary)
    }
  }
}

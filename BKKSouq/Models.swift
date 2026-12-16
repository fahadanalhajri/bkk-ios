import Foundation
import CoreLocation

struct PlaceHours: Codable, Hashable {
  let weekday: Int; let open_time: String?; let close_time: String?
  let closes_next_day: Bool?; let is_closed: Bool?
}
struct PlaceDistrict: Codable, Hashable { let ar: String?; let en: String?; let th: String? }

struct Place: Codable, Identifiable, Hashable {
  let id: String; let type: String; let slug: String
  let name: String?; let nameEn: String?; let description: String?
  let district: PlaceDistrict?; let area: String?; let address: String?
  let website: String?; let station: String?; let mapsURL: String?
  let tags: [String]; let whatYouFind: String?; let whoItSuits: String?
  let transport: String?; let lat: Double?; let lng: Double?
  let imageURL: String?; let photoAttribution: String?; let hours: [PlaceHours]
  var districtAr: String? { district?.ar }
  var title: String { name ?? nameEn ?? slug }
  var typeAr: String {
    ["coffee_shop":"قهوة","mall":"مول","restaurant":"مطعم","attraction":"معلم","area":"منطقة",
     "market":"سوق","temple":"معبد","landmark":"معلم","park":"حديقة","museum":"متحف","spa":"سبا",
     "mosque":"مسجد","shopping_essential":"تسوق","money_exchange":"صرافة","street":"شارع",
     "prayer_room":"مصلى"][type] ?? type
  }
  /// Halal only when the site data itself says so (tag or description); never assumed.
  var isHalal: Bool { tags.contains("halal") || (description ?? "").contains("حلال") }
  var coordinate: CLLocationCoordinate2D? {
    guard let lat, let lng else { return nil }
    return CLLocationCoordinate2D(latitude: lat, longitude: lng)
  }
  func distanceKm(from other: CLLocationCoordinate2D) -> Double? {
    guard let c = coordinate else { return nil }
    return CLLocation(latitude: c.latitude, longitude: c.longitude)
      .distance(from: CLLocation(latitude: other.latitude, longitude: other.longitude)) / 1000
  }
}
enum PlaceStore {
  static func load() -> [Place] {
    guard let url = Bundle.main.url(forResource: "places", withExtension: "json"),
          let data = try? Data(contentsOf: url),
          let places = try? JSONDecoder().decode([Place].self, from: data) else { return [] }
    return places
  }
}

/// Featured samples exactly as labelled on bkksouq.com until real shops join.
struct FeaturedSample: Identifiable {
  let id = UUID(); let title: String; let subtitle: String
}
let featuredShops = [
  FeaturedSample(title: "محل مميز (عينة)", subtitle: "سوق بلاتينيوم"),
  FeaturedSample(title: "محل مميز (عينة)", subtitle: "MBK"),
  FeaturedSample(title: "محل مميز (عينة)", subtitle: "تشاتوتشاك"),
]
let featuredProducts = [
  FeaturedSample(title: "منتج مميز (عينة)", subtitle: "490 بات"),
  FeaturedSample(title: "منتج مميز (عينة)", subtitle: "990 بات"),
]
/// Ad banners rotate from this one list; default is the house "advertise here" banner.
struct AdBanner: Identifiable { let id = UUID(); let title: String; let subtitle: String; let url: String }
let homeAdBanners = [
  AdBanner(title: "أعلن هنا — محلك يوصل لزوار بانكوك الخليجيين",
           subtitle: "مساحة إعلانية في واجهة BKK Souq", url: "https://bkksouq.com/advertise"),
]
let safrahWhatsApp = "97470702006" // same central number as bkksouq.com (src/lib/safrah.ts)

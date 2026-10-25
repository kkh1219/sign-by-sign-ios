import Foundation
import MapKit

@main
struct MapKitSmoke {
    static func main() async {
        let request = MKLocalSearch.Request()
        request.naturalLanguageQuery = "GS25"
        request.region = MKCoordinateRegion(
            center: CLLocationCoordinate2D(latitude: 37.5665, longitude: 126.9780),
            latitudinalMeters: 400, longitudinalMeters: 400)
        do {
            let response = try await MKLocalSearch(request: request).start()
            let sample = response.mapItems.prefix(5).map { item in
                ["name": item.name ?? "", "category": item.pointOfInterestCategory?.rawValue ?? "unknown"]
            }
            print("\(response.mapItems.count) nearby results: \(sample)")
        } catch {
            fputs("MapKit lookup failed: \(error)\n", stderr)
            exit(1)
        }
    }
}

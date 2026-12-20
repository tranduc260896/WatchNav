import SwiftUI
import MapKit
import UIKit

struct NavigationMapView: UIViewRepresentable {
    let route: NavRoute?
    let screenMode: AppScreenMode
    let userCoordinate: Coordinate?
    let simulatedCoordinate: Coordinate?
    let snappedCoordinate: Coordinate?
    let heading: Double
    let isFollowingUser: Bool
    let recenterTrigger: Int
    let onUserPan: () -> Void
    let onLongPressCoordinate: (Coordinate) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    func makeUIView(context: Context) -> MKMapView {
        let mapView = MKMapView(frame: .zero)
        mapView.delegate = context.coordinator
        mapView.showsUserLocation = true
        mapView.showsCompass = false
        mapView.showsScale = false
        mapView.pointOfInterestFilter = .includingAll
        mapView.isPitchEnabled = true
        mapView.isRotateEnabled = true

        // Default camera centered on Ho Chi Minh City until GPS arrives
        let initialRegion = MKCoordinateRegion(
            center: NavigationViewModel.defaultOrigin.clCoordinate,
            latitudinalMeters: 3500,
            longitudinalMeters: 3500
        )
        mapView.setRegion(initialRegion, animated: false)

        let longPress = UILongPressGestureRecognizer(
            target: context.coordinator,
            action: #selector(Coordinator.handleLongPress(_:))
        )
        longPress.minimumPressDuration = 0.55
        mapView.addGestureRecognizer(longPress)

        let pan = UIPanGestureRecognizer(
            target: context.coordinator,
            action: #selector(Coordinator.handlePan(_:))
        )
        pan.delegate = context.coordinator
        mapView.addGestureRecognizer(pan)

        return mapView
    }

    func updateUIView(_ mapView: MKMapView, context: Context) {
        context.coordinator.parent = self

        // 1. Update route polyline & destination pin only when route changes
        if context.coordinator.lastRoute != route {
            context.coordinator.lastRoute = route
            mapView.removeOverlays(mapView.overlays)

            if let oldDest = context.coordinator.destinationAnnotation {
                mapView.removeAnnotation(oldDest)
                context.coordinator.destinationAnnotation = nil
            }

            if let route, route.coordinates.count >= 2 {
                let clCoords = route.coordinates.map(\.clCoordinate)
                let polyline = MKPolyline(coordinates: clCoords, count: clCoords.count)
                mapView.addOverlay(polyline)

                let pin = MKPointAnnotation()
                pin.coordinate = route.destinationCoordinate.clCoordinate
                pin.title = route.destinationName
                mapView.addAnnotation(pin)
                context.coordinator.destinationAnnotation = pin
            }
        }

        // 2. Update simulated puck annotation when simulating
        if let sim = simulatedCoordinate {
            if let existing = context.coordinator.simulatorAnnotation {
                existing.coordinate = sim.clCoordinate
            } else {
                let puck = SimulatorPuckAnnotation()
                puck.coordinate = sim.clCoordinate
                puck.title = "Vị trí giả lập"
                mapView.addAnnotation(puck)
                context.coordinator.simulatorAnnotation = puck
            }
        } else if let existing = context.coordinator.simulatorAnnotation {
            mapView.removeAnnotation(existing)
            context.coordinator.simulatorAnnotation = nil
        }

        // 3. Camera updates
        let didTriggerRecenter = context.coordinator.lastRecenterTrigger != recenterTrigger
        if didTriggerRecenter {
            context.coordinator.lastRecenterTrigger = recenterTrigger
        }

        switch screenMode {
        case .idle:
            if didTriggerRecenter, let user = userCoordinate {
                let region = MKCoordinateRegion(
                    center: user.clCoordinate,
                    latitudinalMeters: 1400,
                    longitudinalMeters: 1400
                )
                mapView.setRegion(region, animated: true)
            } else if !context.coordinator.didCenterOnFirstGPS, let user = userCoordinate {
                context.coordinator.didCenterOnFirstGPS = true
                let region = MKCoordinateRegion(
                    center: user.clCoordinate,
                    latitudinalMeters: 1800,
                    longitudinalMeters: 1800
                )
                mapView.setRegion(region, animated: true)
            }

        case .routePreview:
            if didTriggerRecenter, let polyline = mapView.overlays.first as? MKPolyline {
                let padding = UIEdgeInsets(top: 130, left: 48, bottom: 260, right: 48)
                mapView.setVisibleMapRect(polyline.boundingMapRect, edgePadding: padding, animated: true)
            }

        case .navigating:
            if isFollowingUser || didTriggerRecenter {
                let focus = snappedCoordinate ?? simulatedCoordinate ?? userCoordinate
                if let focus {
                    let camera = MKMapCamera(
                        lookingAtCenter: focus.clCoordinate,
                        fromDistance: 420,
                        pitch: 48,
                        heading: heading
                    )
                    mapView.setCamera(camera, animated: true)
                }
            }

        case .arrived:
            if didTriggerRecenter, let dest = route?.destinationCoordinate {
                let region = MKCoordinateRegion(
                    center: dest.clCoordinate,
                    latitudinalMeters: 450,
                    longitudinalMeters: 450
                )
                mapView.setRegion(region, animated: true)
            }
        }
    }

    final class SimulatorPuckAnnotation: MKPointAnnotation {}

    final class Coordinator: NSObject, MKMapViewDelegate, UIGestureRecognizerDelegate {
        var parent: NavigationMapView
        var lastRoute: NavRoute?
        var lastRecenterTrigger: Int = -1
        var didCenterOnFirstGPS: Bool = false
        var destinationAnnotation: MKPointAnnotation?
        var simulatorAnnotation: SimulatorPuckAnnotation?

        init(_ parent: NavigationMapView) {
            self.parent = parent
        }

        func mapView(_ mapView: MKMapView, rendererFor overlay: MKOverlay) -> MKOverlayRenderer {
            if let polyline = overlay as? MKPolyline {
                let renderer = MKPolylineRenderer(polyline: polyline)
                renderer.strokeColor = UIColor(red: 0.06, green: 0.78, blue: 0.49, alpha: 0.95)
                renderer.lineWidth = 7.0
                renderer.lineCap = .round
                renderer.lineJoin = .round
                return renderer
            }
            return MKOverlayRenderer(overlay: overlay)
        }

        func mapView(_ mapView: MKMapView, viewFor annotation: MKAnnotation) -> MKAnnotationView? {
            if annotation is MKUserLocation { return nil }

            if annotation is SimulatorPuckAnnotation {
                let id = "SimulatorPuck"
                let view = mapView.dequeueReusableAnnotationView(withIdentifier: id)
                    ?? MKAnnotationView(annotation: annotation, reuseIdentifier: id)
                view.annotation = annotation
                view.frame = CGRect(x: 0, y: 0, width: 22, height: 22)
                view.backgroundColor = UIColor.systemBlue
                view.layer.cornerRadius = 11
                view.layer.borderColor = UIColor.white.cgColor
                view.layer.borderWidth = 3.0
                view.layer.shadowColor = UIColor.black.cgColor
                view.layer.shadowOpacity = 0.4
                view.layer.shadowRadius = 4
                return view
            }

            let id = "DestinationPin"
            let marker = (mapView.dequeueReusableAnnotationView(withIdentifier: id) as? MKMarkerAnnotationView)
                ?? MKMarkerAnnotationView(annotation: annotation, reuseIdentifier: id)
            marker.annotation = annotation
            marker.markerTintColor = UIColor.systemRed
            marker.glyphImage = UIImage(systemName: "flag.fill")
            return marker
        }

        @objc func handleLongPress(_ gesture: UILongPressGestureRecognizer) {
            guard gesture.state == .began, let mapView = gesture.view as? MKMapView else { return }
            let point = gesture.location(in: mapView)
            let coord = mapView.convert(point, toCoordinateFrom: mapView)
            let feedback = UIImpactFeedbackGenerator(style: .medium)
            feedback.impactOccurred()
            parent.onLongPressCoordinate(Coordinate(coord))
        }

        @objc func handlePan(_ gesture: UIPanGestureRecognizer) {
            if gesture.state == .began {
                parent.onUserPan()
            }
        }

        func gestureRecognizer(
            _ gestureRecognizer: UIGestureRecognizer,
            shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer
        ) -> Bool {
            true
        }
    }
}

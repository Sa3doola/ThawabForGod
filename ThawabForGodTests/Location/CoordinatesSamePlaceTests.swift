//
//  CoordinatesSamePlaceTests.swift
//  ThawabForGodTests
//

import Foundation
import Testing
@testable import ThawabForGod

/// `Coordinates.isSamePlace(as:)`, the one rule for whether a live fix is a move.
struct CoordinatesSamePlaceTests {

    private let cairo = Coordinates(latitude: 30.0444, longitude: 31.2357)

    @Test func aPointIsTheSamePlaceAsItself() {
        #expect(cairo.isSamePlace(as: cairo))
    }

    /// About 330 metres north — the jitter of two fixes at the kilometre the app asks for.
    @Test func aFewHundredMetresIsTheSamePlace() {
        let nearby = Coordinates(latitude: cairo.latitude + 0.003, longitude: cairo.longitude)
        #expect(cairo.isSamePlace(as: nearby))
        #expect(nearby.isSamePlace(as: cairo))
    }

    /// About 1.1 km north: just past the radius, so a real move.
    @Test func justBeyondAKilometreIsAMove() {
        let moved = Coordinates(latitude: cairo.latitude + 0.01, longitude: cairo.longitude)
        #expect(!cairo.isSamePlace(as: moved))
    }

    /// Longitude degrees shrink towards the poles: 0.01° east is about 1 km in Cairo but under
    /// 200 metres at 80° north, which is why this is a distance and not a difference of degrees.
    @Test func theRadiusIsInMetresNotDegrees() {
        let arctic = Coordinates(latitude: 80, longitude: 15)
        #expect(arctic.isSamePlace(as: Coordinates(latitude: 80, longitude: 15.01)))
        #expect(!cairo.isSamePlace(as: Coordinates(latitude: cairo.latitude, longitude: cairo.longitude + 0.02)))
    }

    /// Two points either side of the antimeridian are a couple of hundred metres apart, not a
    /// world away.
    @Test func theAntimeridianIsNotAWall() {
        let west = Coordinates(latitude: -16.5, longitude: 179.999)
        let east = Coordinates(latitude: -16.5, longitude: -179.999)
        #expect(west.isSamePlace(as: east))
    }
}

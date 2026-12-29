import Foundation
import Testing
@testable import towerbird

struct StationDecodingTests {
    @Test
    func stationsDecodeUnknownEnumsAndWideIdentifiers() throws {
        let json = #"""
        {"data":{"id":7,"siteId":"WAW001","status":"retired","isConfirmed":true,"newField":{"x":1},
         "operator":{"id":3,"name":"Orange","sortPriority":1,"links":[]},
         "createdAt":"2026-01-02T03:04:05.678Z","updatedAt":"2026-01-02T03:04:05Z",
         "cells":[
           {"id":1,"rat":"nr","mode":"sa","gnbid":4294967295,"nci":68719476735,"cellType":"macro"},
           {"id":2,"rat":"cdma","mode":"weird","cellType":"giant"},
           {"id":3,"rat":"lte","enbid":123456,"eci":31604737,"cellType":null}
         ]}}
        """#
        let station = try decoded(Envelope<Station>.self, json).data

        #expect(station.status == .other)
        #expect(station.operatorInfo?.name == "Orange")
        let createdAt = try #require(station.createdAt)
        #expect(abs(createdAt.timeIntervalSince1970 - 1_767_323_045.678) < 0.000_5)
        #expect(station.updatedAt == Date(timeIntervalSince1970: 1_767_323_045))
        let cells = try #require(station.cells)
        #expect(cells[0].gnbid == 4_294_967_295)
        #expect(cells[0].nci == 68_719_476_735)
        #expect(cells[0].mode == .sa)
        #expect(cells[0].cellType == .macro)
        #expect(cells[1].rat == .cdma)
        #expect(cells[1].mode == .other)
        #expect(cells[1].cellType == .other)
        #expect(cells[2].cellType == nil)
        #expect(cells[2].enbid == 123_456)
        #expect(cells[2].eci == 31_604_737)
    }

    @Test
    func aStationShowsItsSiteIdThenNodeNameThenNumber() throws {
        func station(_ fields: String) throws -> Station {
            try decoded(Station.self, #"{"id":42,"status":"active","isConfirmed":false"# + fields + "}")
        }
        #expect(try station(#","siteId":"1862","nodeName":"N1""#).displayID == "1862")
        #expect(try station(#","nodeName":"N1""#).displayID == "N1")
        #expect(try station("").displayID == "#42")
    }

    @Test
    func historyValuesKeepTheirJsonShape() throws {
        let json = #"""
        {"id":1,"createdAt":"2026-03-01T10:00:00Z","changes":[{"kind":"station","action":"update",
         "fields":[{"field":"azimuths","from":[120,null],"to":null},{"field":"location","to":{"city":"Kraków","id":5}}]}]}
        """#
        let item = try decoded(HistoryItem.self, json)
        let fields = try #require(item.changes.first?.fields)

        #expect(fields[0].from == .array([.number(120), .null]))
        #expect(fields[0].to == nil)
        let location = try #require(fields[1].to)
        #expect(location["id"] == .number(5))
        #expect(location["city"] == .string("Kraków"))
        #expect(item.createdAt == Date(timeIntervalSince1970: 1_772_359_200))
    }

    @Test
    func jsonNumbersOneAndZeroStayNumbers() throws {
        let value = try decoded(JSONValue.self, "[1,0,true,false,1.5,\"1\"]")
        #expect(value == .array([.number(1), .number(0), .bool(true), .bool(false), .number(1.5), .string("1")]))
    }

    @Test
    func historyKindsAndActionsTheAppDoesNotKnowAreOther() throws {
        let json = #"{"id":1,"createdAt":"2026-03-01T10:00:00Z","source":"robot","changes":[{"kind":"antennas","action":"merge","revertStatus":"later"}]}"#
        let item = try decoded(HistoryItem.self, json)
        let change = try #require(item.changes.first)
        #expect(item.source == .other)
        #expect(change.kind == .other)
        #expect(change.action == .other)
        #expect(change.revertStatus == .other)
    }

    @Test
    func aUserWithoutANameOrUsernameIsADeletedAccount() throws {
        let named = try decoded(UserRef.self, #"{"id":"a","username":"ed","name":"Editor"}"#)
        let unnamed = try decoded(UserRef.self, #"{"id":"a","username":"ed","name":null}"#)
        let deleted = try decoded(UserRef.self, #"{"id":"a"}"#)
        #expect(named.displayName == "Editor")
        #expect(unnamed.displayName == "ed")
        #expect(deleted.displayName == String(localized: "Deleted account"))
    }
}

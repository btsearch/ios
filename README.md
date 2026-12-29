<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset=".github/readme/banner-dark.webp">
    <img src=".github/readme/banner-light.webp" alt="towerbird: base stations around you, on iPhone and iPad">
  </picture>
</p>

<p align="center">
  <a href="https://github.com/btsearch/android">Android app</a> &nbsp;&nbsp;
  <a href="https://btsearch.pl">btsearch.pl</a>
</p>

**towerbird** is an iPhone and iPad app that shows mobile network cells, sectors and base stations on a map. It shows which mobile network operates in a given area, on which frequency bands and in which direction the antennas are pointed.

On iOS 26 and later, **towerbird** features Liquid Glass design.

<table>
  <tr>
    <td align="center"><img src=".github/readme/map.webp" alt="Map with a station card open" width="200"></td>
    <td align="center"><img src=".github/readme/station.webp" alt="Cells of a station, grouped by band" width="200"></td>
    <td align="center"><img src=".github/readme/layers.webp" alt="Map styles and layers" width="200"></td>
    <td align="center"><img src=".github/readme/search.webp" alt="Search results for places and stations" width="200"></td>
  </tr>
  <tr>
    <td align="center">Map</td>
    <td align="center">Station</td>
    <td align="center">Layers</td>
    <td align="center">Search</td>
  </tr>
  <tr>
    <td align="center"><img src=".github/readme/azimuths.webp" alt="Directions of a station with their bands" width="200"></td>
    <td align="center"><img src=".github/readme/antennas.webp" alt="Antenna models, heights and tilts from an EMF report" width="200"></td>
    <td align="center"><img src=".github/readme/terrain.webp" alt="Terrain profile between you and a station" width="200"></td>
    <td align="center"><img src=".github/readme/filters.webp" alt="Filters for operators and data source" width="200"></td>
  </tr>
  <tr>
    <td align="center">Azimuths</td>
    <td align="center">Antennas</td>
    <td align="center">Terrain</td>
    <td align="center">Filters</td>
  </tr>
</table>

## What it does

**Map and stations**

- find sites by coordinates, address or ID, filter by technology, network or band
- see antennas azimuths, microwave links, coverage reported by other users, planned EMF measurements
- see cells, EMF measurements, permits, photos, history of changes
- check if there is LOS (line of sight) to a site
- with an account: create your lists of masts, get notifications about changes to masts, propose corrections

On **iPad**, search, filters and base station details are shown next to the map. If keyboard is attached, ⌘F focuses on search field and Esc key closes side panel.

## iPhone or Android?

Both apps show base stations and details on a map. Only [Android app](https://github.com/btsearch/android) can show currently used cells, save measurements and do speedtests, as this information is not available for apps on iOS.

## Your data

- towerbird can be used without account and does not contain any analytics
- towerbird does not perform any mobile network measurements and does not send any measurements made by your phone
- Location access is optional and only used to show your location on map, calculate distance to base stations and show relief profile
- EXIF location data is removed from photos before uploading
- You sign in on the server's own page, so the app never sees your password.

## Something doesn't work?

Please [open an issue](https://github.com/btsearch/ios/issues) and include:

- model of your phone and iOS version
- version of towerbird
- description of the problem and what you were doing when it happened, a screenshot would help

Missing or wrong data is best corrected directly in towerbird or on [btsearch.pl](https://btsearch.pl)

---

<sub>Map data © OpenStreetMap contributors, map style © CARTO. towerbird is not associated with mobile networks or Apple in any way. Names and logos belong to their respective owners.</sub>

SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
GO

-- ============================================================================
-- CelestialDatabase
-- A SQL Server database for cataloguing celestial bodies (stars, planets,
-- Messier objects, asteroids, moons, comets, deep-sky objects, etc.)
-- with equatorial coordinates (Right Ascension / Declination).
--
-- Apparent magnitude is stored in CelestialBody.Magnitude.
--   * Lower (more negative) = brighter. Sun ~ -26.7, Sirius ~ -1.46.
--   * "Magnitude +6 or greater" (fainter objects)  -> WHERE Magnitude >= 6.0
--   * "Magnitude 6 or brighter" (naked-eye limit) -> WHERE Magnitude <= 6.0
-- ============================================================================

IF DB_ID(N'CelestialDatabase') IS NULL
BEGIN
    CREATE DATABASE CelestialDatabase;
END
GO

USE CelestialDatabase;
GO

-- ----------------------------------------------------------------------------
-- Schemas / lookup tables
-- ----------------------------------------------------------------------------
IF OBJECT_ID(N'dbo.BodyType', N'U') IS NULL
CREATE TABLE dbo.BodyType (
    BodyTypeID   INT IDENTITY(1,1) NOT NULL PRIMARY KEY,
    TypeName     NVARCHAR(50)  NOT NULL UNIQUE,
    Description  NVARCHAR(255) NULL
);
GO

IF OBJECT_ID(N'dbo.Constellation', N'U') IS NULL
CREATE TABLE dbo.Constellation (
    ConstellationID INT IDENTITY(1,1) NOT NULL PRIMARY KEY,
    Name           NVARCHAR(50) NOT NULL UNIQUE,
    Abbreviation   NVARCHAR(5)  NULL,
    Genitive       NVARCHAR(50) NULL
);
GO

-- ----------------------------------------------------------------------------
-- Core catalogue table
-- ----------------------------------------------------------------------------
IF OBJECT_ID(N'dbo.CelestialBody', N'U') IS NULL
CREATE TABLE dbo.CelestialBody (
    BodyID          BIGINT IDENTITY(1,1) NOT NULL PRIMARY KEY,
    Name            NVARCHAR(100) NOT NULL,
    CommonName      NVARCHAR(100) NULL,
    BodyTypeID      INT           NOT NULL,
    Magnitude       DECIMAL(6,2)  NULL,          -- apparent visual magnitude
    RA_Hours        DECIMAL(10,6) NULL,          -- 0.000000 .. 23.999999
    DEC_Degrees     DECIMAL(9,6)  NULL,          -- -90.000000 .. +90.000000
    Distance_LY     DECIMAL(18,6) NULL,          -- distance in light-years
    ConstellationID INT           NULL,
    Description     NVARCHAR(MAX) NULL,
    DiscoveredBy    NVARCHAR(100) NULL,
    DiscoveryYear   INT           NULL,
    CreatedAt       DATETIME2(3)  NOT NULL DEFAULT SYSUTCDATETIME(),
    UpdatedAt       DATETIME2(3)  NOT NULL DEFAULT SYSUTCDATETIME(),
    CONSTRAINT FK_CelestialBody_BodyType
        FOREIGN KEY (BodyTypeID) REFERENCES dbo.BodyType(BodyTypeID),
    CONSTRAINT FK_CelestialBody_Constellation
        FOREIGN KEY (ConstellationID) REFERENCES dbo.Constellation(ConstellationID),
    CONSTRAINT CK_CelestialBody_RA
        CHECK (RA_Hours IS NULL OR (RA_Hours >= 0 AND RA_Hours < 24)),
    CONSTRAINT CK_CelestialBody_DEC
        CHECK (DEC_Degrees IS NULL OR (DEC_Degrees >= -90 AND DEC_Degrees <= 90)),
    CONSTRAINT CK_CelestialBody_Magnitude
        CHECK (Magnitude IS NULL OR Magnitude BETWEEN -30 AND 30)
);
GO

-- Computed column: RA expressed in degrees (RA_hours * 15)
IF COL_LENGTH(N'dbo.CelestialBody', N'RA_Degrees') IS NULL
    ALTER TABLE dbo.CelestialBody ADD RA_Degrees AS (RA_Hours * 15.0) PERSISTED;
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name=N'IX_CelestialBody_Magnitude' AND object_id=OBJECT_ID(N'dbo.CelestialBody'))
    CREATE INDEX IX_CelestialBody_Magnitude ON dbo.CelestialBody(Magnitude);
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name=N'IX_CelestialBody_RA_DEC' AND object_id=OBJECT_ID(N'dbo.CelestialBody'))
    CREATE INDEX IX_CelestialBody_RA_DEC ON dbo.CelestialBody(RA_Hours, DEC_Degrees);
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name=N'IX_CelestialBody_Type' AND object_id=OBJECT_ID(N'dbo.CelestialBody'))
    CREATE INDEX IX_CelestialBody_Type ON dbo.CelestialBody(BodyTypeID);
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name=N'IX_CelestialBody_Name' AND object_id=OBJECT_ID(N'dbo.CelestialBody'))
    CREATE INDEX IX_CelestialBody_Name ON dbo.CelestialBody(Name);
GO

-- ----------------------------------------------------------------------------
-- Specialised (1:1) detail tables
-- ----------------------------------------------------------------------------
IF OBJECT_ID(N'dbo.Star', N'U') IS NULL
CREATE TABLE dbo.Star (
    BodyID           BIGINT NOT NULL PRIMARY KEY,
    SpectralType     NVARCHAR(10)   NULL,
    SurfaceTempK     INT            NULL,
    LuminositySolar  DECIMAL(18,6)  NULL,
    MassSolar        DECIMAL(18,6)  NULL,
    RadiusSolar      DECIMAL(18,6)  NULL,
    ParallaxMas      DECIMAL(12,6)  NULL,   -- milliarcseconds
    ProperMotionRA   DECIMAL(12,6)  NULL,   -- mas/yr
    ProperMotionDec  DECIMAL(12,6)  NULL,   -- mas/yr
    CONSTRAINT FK_Star_Body FOREIGN KEY (BodyID)
        REFERENCES dbo.CelestialBody(BodyID) ON DELETE CASCADE
);
GO

IF OBJECT_ID(N'dbo.Planet', N'U') IS NULL
CREATE TABLE dbo.Planet (
    BodyID            BIGINT NOT NULL PRIMARY KEY,
    PlanetClass       NVARCHAR(50)  NULL,   -- terrestrial, gas giant, ice giant, dwarf
    MassEarth         DECIMAL(18,6) NULL,
    RadiusEarth       DECIMAL(18,6) NULL,
    OrbitalPeriodDays DECIMAL(18,6) NULL,
    SemiMajorAxisAU   DECIMAL(18,6) NULL,
    Eccentricity      DECIMAL(10,8) NULL,
    InclinationDeg    DECIMAL(8,4)  NULL,
    RotationPeriodHrs DECIMAL(12,6) NULL,
    HasRings          BIT           NULL,
    Atmosphere        NVARCHAR(255) NULL,
    CONSTRAINT FK_Planet_Body FOREIGN KEY (BodyID)
        REFERENCES dbo.CelestialBody(BodyID) ON DELETE CASCADE
);
GO

IF OBJECT_ID(N'dbo.Moon', N'U') IS NULL
CREATE TABLE dbo.Moon (
    BodyID            BIGINT NOT NULL PRIMARY KEY,
    ParentBodyID      BIGINT NOT NULL,
    DiameterKm        DECIMAL(12,3) NULL,
    MassKg            DECIMAL(30,6) NULL,
    OrbitalPeriodDays DECIMAL(12,6) NULL,
    SemiMajorAxisKm   DECIMAL(18,3) NULL,
    CONSTRAINT FK_Moon_Body   FOREIGN KEY (BodyID)
        REFERENCES dbo.CelestialBody(BodyID) ON DELETE CASCADE,
    CONSTRAINT FK_Moon_Parent FOREIGN KEY (ParentBodyID)
        REFERENCES dbo.CelestialBody(BodyID)
);
GO

IF OBJECT_ID(N'dbo.Asteroid', N'U') IS NULL
CREATE TABLE dbo.Asteroid (
    BodyID            BIGINT NOT NULL PRIMARY KEY,
    AsteroidClass     NVARCHAR(50)  NULL,   -- main-belt, NEO, Trojan, KBO, ...
    DiameterKm        DECIMAL(12,3) NULL,
    OrbitalPeriodDays DECIMAL(12,6) NULL,
    SemiMajorAxisAU   DECIMAL(12,6) NULL,
    Eccentricity      DECIMAL(10,8) NULL,
    InclinationDeg    DECIMAL(8,4)  NULL,
    Albedo            DECIMAL(6,4)  NULL,
    CONSTRAINT FK_Asteroid_Body FOREIGN KEY (BodyID)
        REFERENCES dbo.CelestialBody(BodyID) ON DELETE CASCADE
);
GO

IF OBJECT_ID(N'dbo.Comet', N'U') IS NULL
CREATE TABLE dbo.Comet (
    BodyID             BIGINT NOT NULL PRIMARY KEY,
    CometType          NVARCHAR(50)  NULL,   -- short-period, long-period, sungrazer
    OrbitalPeriodYears DECIMAL(12,6) NULL,
    PerihelionAU       DECIMAL(12,6) NULL,
    AphelionAU         DECIMAL(12,6) NULL,
    InclinationDeg     DECIMAL(8,4)  NULL,
    Eccentricity       DECIMAL(10,8) NULL,
    LastPerihelion     DATE          NULL,
    NextPerihelion     DATE          NULL,
    CONSTRAINT FK_Comet_Body FOREIGN KEY (BodyID)
        REFERENCES dbo.CelestialBody(BodyID) ON DELETE CASCADE
);
GO

IF OBJECT_ID(N'dbo.MessierObject', N'U') IS NULL
CREATE TABLE dbo.MessierObject (
    BodyID              BIGINT NOT NULL PRIMARY KEY,
    MessierNumber       INT    NOT NULL UNIQUE,
    NGCNumber           INT    NULL,
    ObjectType          NVARCHAR(50)  NULL,   -- galaxy, nebula, cluster, supernova remnant
    Distance_KLY        DECIMAL(12,3) NULL,    -- thousands of light-years
    ApparentSizeArcmin  DECIMAL(8,2)  NULL,
    CONSTRAINT FK_Messier_Body FOREIGN KEY (BodyID)
        REFERENCES dbo.CelestialBody(BodyID) ON DELETE CASCADE,
    CONSTRAINT CK_Messier_Number CHECK (MessierNumber BETWEEN 1 AND 110)
);
GO

IF OBJECT_ID(N'dbo.DeepSkyObject', N'U') IS NULL
CREATE TABLE dbo.DeepSkyObject (
    BodyID             BIGINT NOT NULL PRIMARY KEY,
    Catalogue          NVARCHAR(20)  NULL,   -- NGC, IC, Caldwell, ...
    CatalogueNumber    NVARCHAR(20)  NULL,
    ObjectType         NVARCHAR(50)  NULL,
    Distance_KLY       DECIMAL(12,3) NULL,
    ApparentSizeArcmin DECIMAL(8,2)  NULL,
    CONSTRAINT FK_DSO_Body FOREIGN KEY (BodyID)
        REFERENCES dbo.CelestialBody(BodyID) ON DELETE CASCADE
);
GO

-- ----------------------------------------------------------------------------
-- Observation log (optional)
-- ----------------------------------------------------------------------------
IF OBJECT_ID(N'dbo.Observation', N'U') IS NULL
CREATE TABLE dbo.Observation (
    ObservationID BIGINT IDENTITY(1,1) NOT NULL PRIMARY KEY,
    BodyID       BIGINT NOT NULL,
    ObservedAt   DATETIME2(3) NOT NULL DEFAULT SYSUTCDATETIME(),
    Location     NVARCHAR(100) NULL,
    Seeing       NVARCHAR(50)  NULL,
    Instrument   NVARCHAR(100) NULL,
    Notes        NVARCHAR(MAX) NULL,
    CONSTRAINT FK_Observation_Body FOREIGN KEY (BodyID)
        REFERENCES dbo.CelestialBody(BodyID) ON DELETE CASCADE
);
GO

-- ----------------------------------------------------------------------------
-- Helpful views
-- ----------------------------------------------------------------------------
IF OBJECT_ID(N'dbo.vw_CelestialBodySummary', N'V') IS NOT NULL
    DROP VIEW dbo.vw_CelestialBodySummary;
GO
CREATE VIEW dbo.vw_CelestialBodySummary AS
SELECT
    cb.BodyID,
    cb.Name,
    cb.CommonName,
    bt.TypeName        AS BodyType,
    cb.Magnitude,
    cb.RA_Hours,
    cb.RA_Degrees,
    cb.DEC_Degrees,
    cb.Distance_LY,
    c.Name             AS Constellation,
    c.Abbreviation     AS ConstellationAbbr
FROM dbo.CelestialBody cb
JOIN dbo.BodyType bt ON bt.BodyTypeID = cb.BodyTypeID
LEFT JOIN dbo.Constellation c ON c.ConstellationID = cb.ConstellationID;
GO

IF OBJECT_ID(N'dbo.vw_Mag6OrBrighter', N'V') IS NOT NULL
    DROP VIEW dbo.vw_Mag6OrBrighter;
GO
CREATE VIEW dbo.vw_Mag6OrBrighter AS
SELECT * FROM dbo.vw_CelestialBodySummary WHERE Magnitude IS NOT NULL AND Magnitude <= 6.0;
GO

IF OBJECT_ID(N'dbo.vw_Mag6OrFainter', N'V') IS NOT NULL
    DROP VIEW dbo.vw_Mag6OrFainter;
GO
CREATE VIEW dbo.vw_Mag6OrFainter AS
SELECT * FROM dbo.vw_CelestialBodySummary WHERE Magnitude IS NOT NULL AND Magnitude >= 6.0;
GO

-- ----------------------------------------------------------------------------
-- Seed: body types
-- ----------------------------------------------------------------------------
IF NOT EXISTS (SELECT 1 FROM dbo.BodyType)
INSERT INTO dbo.BodyType (TypeName, Description) VALUES
 (N'Star',              N'Self-luminous celestial body'),
 (N'Planet',            N'Major planet of the Solar System'),
 (N'Dwarf Planet',      N'Dwarf planet'),
 (N'Moon',              N'Natural satellite'),
 (N'Asteroid',          N'Small Solar System body'),
 (N'Comet',             N'Icy small body'),
 (N'Messier Object',    N'Entry in the Messier catalogue'),
 (N'Deep Sky Object',   N'Non-Messier nebula, cluster or galaxy'),
 (N'Galaxy',            N'Galaxy'),
 (N'Nebula',            N'Nebula'),
 (N'Star Cluster',      N'Open or globular cluster');
GO

-- ----------------------------------------------------------------------------
-- Seed: constellations (88 IAU constellations - abbreviated list of common ones)
-- ----------------------------------------------------------------------------
IF NOT EXISTS (SELECT 1 FROM dbo.Constellation)
INSERT INTO dbo.Constellation (Name, Abbreviation, Genitive) VALUES
 (N'Andromeda', N'And', N'Andromedae'),
 (N'Aquarius', N'Aqr', N'Aquarii'),
 (N'Aquila', N'Aql', N'Aquilae'),
 (N'Aries', N'Ari', N'Arietis'),
 (N'Auriga', N'Aur', N'Aurigae'),
 (N'Bootes', N'Boo', N'Bootis'),
 (N'Canis Major', N'CMa', N'Canis Majoris'),
 (N'Canis Minor', N'CMi', N'Canis Minoris'),
 (N'Cancer', N'Cnc', N'Cancri'),
 (N'Capricornus', N'Cap', N'Capricorni'),
 (N'Cassiopeia', N'Cas', N'Cassiopeiae'),
 (N'Centaurus', N'Cen', N'Centauri'),
 (N'Cepheus', N'Cep', N'Cephei'),
 (N'Cetus', N'Cet', N'Ceti'),
 (N'Crux', N'Cru', N'Crucis'),
 (N'Cygnus', N'Cyg', N'Cygni'),
 (N'Draco', N'Dra', N'Draconis'),
 (N'Gemini', N'Gem', N'Geminorum'),
 (N'Hercules', N'Her', N'Herculis'),
 (N'Leo', N'Leo', N'Leonis'),
 (N'Libra', N'Lib', N'Librae'),
 (N'Lyra', N'Lyr', N'Lyrae'),
 (N'Orion', N'Ori', N'Orionis'),
 (N'Pegasus', N'Peg', N'Pegasi'),
 (N'Perseus', N'Per', N'Persei'),
 (N'Pisces', N'Psc', N'Piscium'),
 (N'Sagittarius', N'Sgr', N'Sagittarii'),
 (N'Scorpius', N'Sco', N'Scorpii'),
 (N'Taurus', N'Tau', N'Tauri'),
 (N'Ursa Major', N'UMa', N'Ursae Majoris'),
 (N'Ursa Minor', N'UMi', N'Ursae Minoris'),
 (N'Virgo', N'Vir', N'Virginis');
GO

-- ----------------------------------------------------------------------------
-- Seed: sample celestial bodies
-- ----------------------------------------------------------------------------
DECLARE @tStar INT = (SELECT BodyTypeID FROM dbo.BodyType WHERE TypeName=N'Star');
DECLARE @tPlanet INT = (SELECT BodyTypeID FROM dbo.BodyType WHERE TypeName=N'Planet');
DECLARE @tMoon INT = (SELECT BodyTypeID FROM dbo.BodyType WHERE TypeName=N'Moon');
DECLARE @tAsteroid INT = (SELECT BodyTypeID FROM dbo.BodyType WHERE TypeName=N'Asteroid');
DECLARE @tComet INT = (SELECT BodyTypeID FROM dbo.BodyType WHERE TypeName=N'Comet');
DECLARE @tMessier INT = (SELECT BodyTypeID FROM dbo.BodyType WHERE TypeName=N'Messier Object');

DECLARE @cOri INT = (SELECT ConstellationID FROM dbo.Constellation WHERE Name=N'Orion');
DECLARE @cCMa INT = (SELECT ConstellationID FROM dbo.Constellation WHERE Name=N'Canis Major');
DECLARE @cUMa INT = (SELECT ConstellationID FROM dbo.Constellation WHERE Name=N'Ursa Major');
DECLARE @cUMi INT = (SELECT ConstellationID FROM dbo.Constellation WHERE Name=N'Ursa Minor');
DECLARE @cTau INT = (SELECT ConstellationID FROM dbo.Constellation WHERE Name=N'Taurus');
DECLARE @cAnd INT = (SELECT ConstellationID FROM dbo.Constellation WHERE Name=N'Andromeda');

-- Stars
INSERT INTO dbo.CelestialBody (Name, CommonName, BodyTypeID, Magnitude, RA_Hours, DEC_Degrees, Distance_LY, ConstellationID, Description)
VALUES
 (N'Sun', N'Sol', @tStar, -26.74, 0, 0, 0.0000158, NULL, N'G2V main-sequence star; centre of the Solar System'),
 (N'Sirius', N'Dog Star', @tStar, -1.46, 6.75248, -16.7161, 8.6, @cCMa, N'Brightest star in night sky'),
 (N'Betelgeuse', NULL, @tStar, 0.50, 5.91953, 7.4071, 700, @cOri, N'Red supergiant in Orion'),
 (N'Polaris', N'North Star', @tStar, 1.98, 2.53030, 89.2641, 433, @cUMi, N'Cepheid variable'),
 (N'Vega', NULL, @tStar, 0.03, 18.61565, 38.7837, 25, NULL, N'Alpha Lyrae'),
 (N'Rigel', NULL, @tStar, 0.13, 5.24230, -8.2016, 860, @cOri, N'Blue supergiant');
GO

-- Planets
DECLARE @tPlanet INT = (SELECT BodyTypeID FROM dbo.BodyType WHERE TypeName=N'Planet');
INSERT INTO dbo.CelestialBody (Name, BodyTypeID, Magnitude, RA_Hours, DEC_Degrees, Distance_LY, Description)
VALUES
 (N'Mercury', @tPlanet, -0.4, 0, 0, 0.000006, N'Innermost planet'),
 (N'Venus', @tPlanet, -4.4, 0, 0, 0.0000108, N'Brightest planet'),
 (N'Mars', @tPlanet, -2.0, 0, 0, 0.000024, N'Red planet'),
 (N'Jupiter', @tPlanet, -2.2, 0, 0, 0.00008, N'Largest planet'),
 (N'Saturn', @tPlanet, 0.5, 0, 0, 0.00015, N'Ringed planet'),
 (N'Earth', @tPlanet, -3.9, 0, 0, 0, N'Our home planet');
GO

-- Moon
DECLARE @tMoon INT = (SELECT BodyTypeID FROM dbo.BodyType WHERE TypeName=N'Moon');
INSERT INTO dbo.CelestialBody (Name, BodyTypeID, Magnitude, RA_Hours, DEC_Degrees, Distance_LY, Description)
VALUES (N'Moon', @tMoon, -12.74, 0, 0, 0.0000038, N'Earth natural satellite');
GO

INSERT INTO dbo.Moon (BodyID, ParentBodyID, DiameterKm, MassKg, OrbitalPeriodDays, SemiMajorAxisKm)
SELECT m.BodyID, e.BodyID, 3474.8, 73420000000000000000000.0, 27.32, 384400.0
FROM dbo.CelestialBody m CROSS JOIN dbo.CelestialBody e
WHERE m.Name = N'Moon' AND e.Name = N'Earth';
GO

-- Messier objects
DECLARE @tMessier INT = (SELECT BodyTypeID FROM dbo.BodyType WHERE TypeName=N'Messier Object');
DECLARE @cAnd INT = (SELECT ConstellationID FROM dbo.Constellation WHERE Name=N'Andromeda');
DECLARE @cOri INT = (SELECT ConstellationID FROM dbo.Constellation WHERE Name=N'Orion');
DECLARE @cTau INT = (SELECT ConstellationID FROM dbo.Constellation WHERE Name=N'Taurus');
INSERT INTO dbo.CelestialBody (Name, CommonName, BodyTypeID, Magnitude, RA_Hours, DEC_Degrees, Distance_LY, ConstellationID, Description)
VALUES
 (N'M31', N'Andromeda Galaxy', @tMessier, 3.44, 0.7123, 41.269, 2537000, @cAnd, N'Spiral galaxy'),
 (N'M42', N'Orion Nebula', @tMessier, 4.0, 5.588, -5.391, 1344, @cOri, N'Emission nebula'),
 (N'M45', N'Pleiades', @tMessier, 1.6, 3.791, 24.105, 444, @cTau, N'Open star cluster');
GO

-- Link Messier detail rows
INSERT INTO dbo.MessierObject (BodyID, MessierNumber, ObjectType, Distance_KLY, ApparentSizeArcmin)
SELECT BodyID, 31, N'galaxy', 2537, 178 FROM dbo.CelestialBody WHERE Name=N'M31';
INSERT INTO dbo.MessierObject (BodyID, MessierNumber, ObjectType, Distance_KLY, ApparentSizeArcmin)
SELECT BodyID, 42, N'nebula', 1.344, 85 FROM dbo.CelestialBody WHERE Name=N'M42';
INSERT INTO dbo.MessierObject (BodyID, MessierNumber, ObjectType, Distance_KLY, ApparentSizeArcmin)
SELECT BodyID, 45, N'cluster', 0.444, 110 FROM dbo.CelestialBody WHERE Name=N'M45';
GO

-- Asteroid
DECLARE @tAsteroid INT = (SELECT BodyTypeID FROM dbo.BodyType WHERE TypeName=N'Asteroid');
INSERT INTO dbo.CelestialBody (Name, BodyTypeID, Magnitude, RA_Hours, DEC_Degrees, Distance_LY, Description)
VALUES (N'Ceres', @tAsteroid, 6.9, 0, 0, 0, N'Largest asteroid / dwarf planet');
GO

INSERT INTO dbo.Asteroid (BodyID, AsteroidClass, DiameterKm, OrbitalPeriodDays, SemiMajorAxisAU, Eccentricity)
SELECT BodyID, N'dwarf planet', 939.4, 1681.6, 2.768, 0.0757
FROM dbo.CelestialBody WHERE Name = N'Ceres';
GO

-- Star detail rows
INSERT INTO dbo.Star (BodyID, SpectralType, SurfaceTempK, MassSolar, RadiusSolar)
SELECT BodyID, N'G2V', 5778, 1.0, 1.0 FROM dbo.CelestialBody WHERE Name=N'Sun';
INSERT INTO dbo.Star (BodyID, SpectralType, SurfaceTempK, MassSolar, RadiusSolar)
SELECT BodyID, N'A1V', 9940, 2.06, 1.71 FROM dbo.CelestialBody WHERE Name=N'Sirius';
INSERT INTO dbo.Star (BodyID, SpectralType, SurfaceTempK, MassSolar, RadiusSolar)
SELECT BodyID, N'M1-M2Ia', 3500, 16.5, 887 FROM dbo.CelestialBody WHERE Name=N'Betelgeuse';
GO

-- Planet detail rows
INSERT INTO dbo.Planet (BodyID, PlanetClass, MassEarth, RadiusEarth, OrbitalPeriodDays, SemiMajorAxisAU, HasRings)
SELECT BodyID, N'terrestrial', 0.055, 0.383, 87.97, 0.387, 0 FROM dbo.CelestialBody WHERE Name=N'Mercury';
INSERT INTO dbo.Planet (BodyID, PlanetClass, MassEarth, RadiusEarth, OrbitalPeriodDays, SemiMajorAxisAU, HasRings)
SELECT BodyID, N'terrestrial', 0.815, 0.949, 224.7, 0.723, 0 FROM dbo.CelestialBody WHERE Name=N'Venus';
INSERT INTO dbo.Planet (BodyID, PlanetClass, MassEarth, RadiusEarth, OrbitalPeriodDays, SemiMajorAxisAU, HasRings)
SELECT BodyID, N'terrestrial', 0.107, 0.532, 686.98, 1.524, 0 FROM dbo.CelestialBody WHERE Name=N'Mars';
INSERT INTO dbo.Planet (BodyID, PlanetClass, MassEarth, RadiusEarth, OrbitalPeriodDays, SemiMajorAxisAU, HasRings)
SELECT BodyID, N'gas giant', 317.8, 11.21, 4332.59, 5.204, 1 FROM dbo.CelestialBody WHERE Name=N'Jupiter';
INSERT INTO dbo.Planet (BodyID, PlanetClass, MassEarth, RadiusEarth, OrbitalPeriodDays, SemiMajorAxisAU, HasRings)
SELECT BodyID, N'gas giant', 95.2, 9.45, 10759.22, 9.582, 1 FROM dbo.CelestialBody WHERE Name=N'Saturn';
INSERT INTO dbo.Planet (BodyID, PlanetClass, MassEarth, RadiusEarth, OrbitalPeriodDays, SemiMajorAxisAU, HasRings)
SELECT BodyID, N'terrestrial', 1.0, 1.0, 365.25, 1.0, 0 FROM dbo.CelestialBody WHERE Name=N'Earth';
GO

PRINT 'CelestialDatabase created and seeded successfully.';
GO
USE CelestialDatabase;
GO
IF COL_LENGTH('dbo.Constellation','VisibleFromNorthern') IS NULL
    ALTER TABLE dbo.Constellation ADD VisibleFromNorthern BIT NOT NULL CONSTRAINT DF_Constellation_VFN DEFAULT (1);
GO
UPDATE dbo.Constellation SET VisibleFromNorthern = 0
WHERE Name IN (N'Apus',N'Ara',N'Carina',N'Chamaeleon',N'Circinus',N'Crux',N'Dorado',N'Grus',N'Horologium',N'Hydrus',N'Indus',N'Mensa',N'Musca',N'Norma',N'Octans',N'Pavo',N'Phoenix',N'Pictor',N'Reticulum',N'Telescopium',N'Triangulum Australe',N'Tucana',N'Volans');
GO
IF OBJECT_ID('dbo.vw_NorthernConstellations','V') IS NOT NULL DROP VIEW dbo.vw_NorthernConstellations;
GO
CREATE VIEW dbo.vw_NorthernConstellations AS
SELECT * FROM dbo.Constellation WHERE VisibleFromNorthern = 1;
GO
PRINT 'Hemisphere column added.';
GO

-- ----------------------------------------------------------------------------
-- Artificial satellites from the CelesTrak SATCAT "VISUAL" catalogue
-- Source: https://celestrak.org/satcat/records.php?GROUP=VISUAL&FORMAT=JSON
-- Retrieved: 2026-12-18. Payloads only (OBJECT_TYPE = 'PAY'); rocket bodies
-- and debris in the same catalogue group are intentionally excluded.
-- Re-running this section does not create duplicates: objects are matched by
-- name and by NORAD catalogue number before insertion.
-- ----------------------------------------------------------------------------
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
GO

IF NOT EXISTS (SELECT 1 FROM dbo.BodyType WHERE TypeName=N'Artificial Satellite')
    INSERT INTO dbo.BodyType (TypeName, Description)
    VALUES (N'Artificial Satellite', N'Human-made spacecraft orbiting Earth (CelesTrak SATCAT payloads)');
GO

IF OBJECT_ID(N'dbo.Satellite', N'U') IS NULL
CREATE TABLE dbo.Satellite (
    BodyID                  BIGINT NOT NULL PRIMARY KEY,
    NoradCatalogID          INT    NOT NULL UNIQUE,
    InternationalDesignator NVARCHAR(20)  NULL,
    ObjectType              NVARCHAR(10)  NULL,   -- PAY (payload)
    OperationalStatus       NVARCHAR(30)  NULL,
    OwnerCode               NVARCHAR(50)  NULL,
    LaunchDate              DATE          NULL,
    DecayDate               DATE          NULL,
    PeriodMinutes           DECIMAL(12,4) NULL,
    InclinationDeg          DECIMAL(8,4)  NULL,
    ApogeeKm                DECIMAL(12,3) NULL,
    PerigeeKm               DECIMAL(12,3) NULL,
    RadarCrossSectionM2     DECIMAL(18,6) NULL,
    OrbitType               NVARCHAR(10)  NULL,
    SourceUrl               NVARCHAR(500) NULL,
    CONSTRAINT FK_Satellite_Body FOREIGN KEY (BodyID)
        REFERENCES dbo.CelestialBody(BodyID) ON DELETE CASCADE
);
GO

CREATE TABLE #SatelliteImport (
    NoradCatalogID          INT NOT NULL,
    Name                    NVARCHAR(100) NOT NULL,
    InternationalDesignator NVARCHAR(20) NULL,
    ObjectType              NVARCHAR(10) NULL,
    OperationalStatus       NVARCHAR(30) NULL,
    OwnerCode               NVARCHAR(50) NULL,
    LaunchDate              DATE NULL,
    DecayDate               DATE NULL,
    PeriodMinutes           DECIMAL(12,4) NULL,
    InclinationDeg          DECIMAL(8,4) NULL,
    ApogeeKm                DECIMAL(12,3) NULL,
    PerigeeKm               DECIMAL(12,3) NULL,
    RadarCrossSectionM2     DECIMAL(18,6) NULL,
    OrbitType               NVARCHAR(10) NULL,
    Description             NVARCHAR(MAX) NULL,
    SourceUrl               NVARCHAR(500) NULL
);
GO

INSERT INTO #SatelliteImport (NoradCatalogID, Name, InternationalDesignator, ObjectType, OperationalStatus, OwnerCode, LaunchDate, DecayDate, PeriodMinutes, InclinationDeg, ApogeeKm, PerigeeKm, RadarCrossSectionM2, OrbitType, Description, SourceUrl)
VALUES
 (694, N'ATLAS CENTAUR 2', N'1963-047A', N'PAY', NULL, N'US', N'1963-11-27', NULL, 101.9100, 30.3500, 1242.000, 456.000, 6.388000, N'ORB', N'Artificial satellite (payload) from the CelesTrak SATCAT VISUAL catalogue. International designator: 1963-047A. Launched: 1963-11-27. Owner: US. Orbit: period 101.91 min; perigee 456 km; apogee 1242 km; inclination 30.35 deg. Source: https://celestrak.org/satcat/records.php?GROUP=VISUAL&FORMAT=JSON', N'https://celestrak.org/satcat/records.php?CATNR=694'),
 (3597, N'OAO 2', N'1968-110A', N'PAY', NULL, N'US', N'1968-12-07', NULL, 99.4900, 34.9900, 739.000, 730.000, 2.288000, N'ORB', N'Artificial satellite (payload) from the CelesTrak SATCAT VISUAL catalogue. International designator: 1968-110A. Launched: 1968-12-07. Owner: US. Orbit: period 99.49 min; perigee 730 km; apogee 739 km; inclination 34.99 deg. Source: https://celestrak.org/satcat/records.php?GROUP=VISUAL&FORMAT=JSON', N'https://celestrak.org/satcat/records.php?CATNR=3597'),
 (3669, N'ISIS 1', N'1969-009A', N'PAY', NULL, N'CA', N'1969-01-30', NULL, 127.3800, 88.4300, 3439.000, 577.000, 1.853000, N'ORB', N'Artificial satellite (payload) from the CelesTrak SATCAT VISUAL catalogue. International designator: 1969-009A. Launched: 1969-01-30. Owner: CA. Orbit: period 127.38 min; perigee 577 km; apogee 3439 km; inclination 88.43 deg. Source: https://celestrak.org/satcat/records.php?GROUP=VISUAL&FORMAT=JSON', N'https://celestrak.org/satcat/records.php?CATNR=3669'),
 (4327, N'SERT 2', N'1970-009A', N'PAY', NULL, N'US', N'1970-02-04', NULL, 105.9800, 99.3000, 1044.000, 1036.000, 4.467000, N'ORB', N'Artificial satellite (payload) from the CelesTrak SATCAT VISUAL catalogue. International designator: 1970-009A. Launched: 1970-02-04. Owner: US. Orbit: period 105.98 min; perigee 1036 km; apogee 1044 km; inclination 99.3 deg. Source: https://celestrak.org/satcat/records.php?GROUP=VISUAL&FORMAT=JSON', N'https://celestrak.org/satcat/records.php?CATNR=4327'),
 (5560, N'ASTEX 1', N'1971-089A', N'PAY', NULL, N'US', N'1971-10-17', NULL, 99.2400, 92.7200, 733.000, 712.000, 8.152000, N'ORB', N'Artificial satellite (payload) from the CelesTrak SATCAT VISUAL catalogue. International designator: 1971-089A. Launched: 1971-10-17. Owner: US. Orbit: period 99.24 min; perigee 712 km; apogee 733 km; inclination 92.72 deg. Source: https://celestrak.org/satcat/records.php?GROUP=VISUAL&FORMAT=JSON', N'https://celestrak.org/satcat/records.php?CATNR=5560'),
 (6153, N'OAO 3 (COPERNICUS)', N'1972-065A', N'PAY', NULL, N'US', N'1972-08-21', NULL, 98.6200, 35.0000, 698.000, 688.000, 6.420000, N'ORB', N'Artificial satellite (payload) from the CelesTrak SATCAT VISUAL catalogue. International designator: 1972-065A. Launched: 1972-08-21. Owner: US. Orbit: period 98.62 min; perigee 688 km; apogee 698 km; inclination 35 deg. Source: https://celestrak.org/satcat/records.php?GROUP=VISUAL&FORMAT=JSON', N'https://celestrak.org/satcat/records.php?CATNR=6153'),
 (10967, N'SEASAT 1', N'1978-064A', N'PAY', N'Nonoperational', N'US', N'1978-06-27', NULL, 99.5600, 108.0200, 739.000, 736.000, 9.412000, N'ORB', N'Artificial satellite (payload) from the CelesTrak SATCAT VISUAL catalogue. International designator: 1978-064A. Launched: 1978-06-27. Owner: US. Operational status: Nonoperational. Orbit: period 99.56 min; perigee 736 km; apogee 739 km; inclination 108.02 deg. Source: https://celestrak.org/satcat/records.php?GROUP=VISUAL&FORMAT=JSON', N'https://celestrak.org/satcat/records.php?CATNR=10967'),
 (14699, N'COSMOS 1536', N'1984-013A', N'PAY', NULL, N'CIS', N'1984-02-08', NULL, 94.3100, 82.5400, 495.000, 476.000, 6.222200, N'ORB', N'Artificial satellite (payload) from the CelesTrak SATCAT VISUAL catalogue. International designator: 1984-013A. Launched: 1984-02-08. Owner: CIS. Orbit: period 94.31 min; perigee 476 km; apogee 495 km; inclination 82.54 deg. Source: https://celestrak.org/satcat/records.php?GROUP=VISUAL&FORMAT=JSON', N'https://celestrak.org/satcat/records.php?CATNR=14699'),
 (16719, N'COSMOS 1743', N'1986-034A', N'PAY', NULL, N'CIS', N'1986-05-15', NULL, 90.1000, 82.5200, 282.000, 276.000, 7.781400, N'ORB', N'Artificial satellite (payload) from the CelesTrak SATCAT VISUAL catalogue. International designator: 1986-034A. Launched: 1986-05-15. Owner: CIS. Orbit: period 90.1 min; perigee 276 km; apogee 282 km; inclination 82.52 deg. Source: https://celestrak.org/satcat/records.php?GROUP=VISUAL&FORMAT=JSON', N'https://celestrak.org/satcat/records.php?CATNR=16719'),
 (16908, N'AJISAI (EGS)', N'1986-061A', N'PAY', N'Operational', N'JPN', N'1986-08-12', NULL, 115.7100, 50.0100, 1496.000, 1479.000, 4.228000, N'ORB', N'Artificial satellite (payload) from the CelesTrak SATCAT VISUAL catalogue. International designator: 1986-061A. Launched: 1986-08-12. Owner: JPN. Operational status: Operational. Orbit: period 115.71 min; perigee 1479 km; apogee 1496 km; inclination 50.01 deg. Source: https://celestrak.org/satcat/records.php?GROUP=VISUAL&FORMAT=JSON', N'https://celestrak.org/satcat/records.php?CATNR=16908'),
 (17589, N'COSMOS 1833', N'1987-027A', N'PAY', NULL, N'CIS', N'1987-03-18', NULL, 101.9100, 70.9200, 864.000, 833.000, 4.106300, N'ORB', N'Artificial satellite (payload) from the CelesTrak SATCAT VISUAL catalogue. International designator: 1987-027A. Launched: 1987-03-18. Owner: CIS. Orbit: period 101.91 min; perigee 833 km; apogee 864 km; inclination 70.92 deg. Source: https://celestrak.org/satcat/records.php?GROUP=VISUAL&FORMAT=JSON', N'https://celestrak.org/satcat/records.php?CATNR=17589'),
 (17973, N'COSMOS 1844', N'1987-041A', N'PAY', NULL, N'CIS', N'1987-05-13', NULL, 101.8000, 70.9000, 867.000, 820.000, 15.057500, N'ORB', N'Artificial satellite (payload) from the CelesTrak SATCAT VISUAL catalogue. International designator: 1987-041A. Launched: 1987-05-13. Owner: CIS. Orbit: period 101.8 min; perigee 820 km; apogee 867 km; inclination 70.9 deg. Source: https://celestrak.org/satcat/records.php?GROUP=VISUAL&FORMAT=JSON', N'https://celestrak.org/satcat/records.php?CATNR=17973'),
 (18187, N'COSMOS 1867', N'1987-060A', N'PAY', NULL, N'CIS', N'1987-07-10', NULL, 100.5900, 65.0100, 801.000, 772.000, 3.293000, N'ORB', N'Artificial satellite (payload) from the CelesTrak SATCAT VISUAL catalogue. International designator: 1987-060A. Launched: 1987-07-10. Owner: CIS. Orbit: period 100.59 min; perigee 772 km; apogee 801 km; inclination 65.01 deg. Source: https://celestrak.org/satcat/records.php?GROUP=VISUAL&FORMAT=JSON', N'https://celestrak.org/satcat/records.php?CATNR=18187'),
 (18958, N'COSMOS 1933', N'1988-020A', N'PAY', NULL, N'CIS', N'1988-03-15', NULL, 94.7500, 82.5100, 508.000, 505.000, 6.947000, N'ORB', N'Artificial satellite (payload) from the CelesTrak SATCAT VISUAL catalogue. International designator: 1988-020A. Launched: 1988-03-15. Owner: CIS. Orbit: period 94.75 min; perigee 505 km; apogee 508 km; inclination 82.51 deg. Source: https://celestrak.org/satcat/records.php?GROUP=VISUAL&FORMAT=JSON', N'https://celestrak.org/satcat/records.php?CATNR=18958'),
 (19210, N'COSMOS 1953', N'1988-050A', N'PAY', NULL, N'CIS', N'1988-06-14', NULL, 93.9800, 82.5100, 475.000, 463.000, 8.131100, N'ORB', N'Artificial satellite (payload) from the CelesTrak SATCAT VISUAL catalogue. International designator: 1988-050A. Launched: 1988-06-14. Owner: CIS. Orbit: period 93.98 min; perigee 463 km; apogee 475 km; inclination 82.51 deg. Source: https://celestrak.org/satcat/records.php?GROUP=VISUAL&FORMAT=JSON', N'https://celestrak.org/satcat/records.php?CATNR=19210'),
 (19573, N'COSMOS 1975', N'1988-093A', N'PAY', NULL, N'CIS', N'1988-10-11', NULL, 94.0300, 82.5200, 478.000, 465.000, 5.014300, N'ORB', N'Artificial satellite (payload) from the CelesTrak SATCAT VISUAL catalogue. International designator: 1988-093A. Launched: 1988-10-11. Owner: CIS. Orbit: period 94.03 min; perigee 465 km; apogee 478 km; inclination 82.52 deg. Source: https://celestrak.org/satcat/records.php?GROUP=VISUAL&FORMAT=JSON', N'https://celestrak.org/satcat/records.php?CATNR=19573'),
 (20261, N'INTERCOSMOS 24', N'1989-080A', N'PAY', NULL, N'CIS', N'1989-09-28', NULL, 114.3000, 82.6100, 2350.000, 498.000, 7.039000, N'ORB', N'Artificial satellite (payload) from the CelesTrak SATCAT VISUAL catalogue. International designator: 1989-080A. Launched: 1989-09-28. Owner: CIS. Orbit: period 114.3 min; perigee 498 km; apogee 2350 km; inclination 82.61 deg. Source: https://celestrak.org/satcat/records.php?GROUP=VISUAL&FORMAT=JSON', N'https://celestrak.org/satcat/records.php?CATNR=20261'),
 (20465, N'COSMOS 2058', N'1990-010A', N'PAY', NULL, N'CIS', N'1990-01-30', NULL, 95.1800, 82.4700, 535.000, 520.000, 8.602800, N'ORB', N'Artificial satellite (payload) from the CelesTrak SATCAT VISUAL catalogue. International designator: 1990-010A. Launched: 1990-01-30. Owner: CIS. Orbit: period 95.18 min; perigee 520 km; apogee 535 km; inclination 82.47 deg. Source: https://celestrak.org/satcat/records.php?GROUP=VISUAL&FORMAT=JSON', N'https://celestrak.org/satcat/records.php?CATNR=20465'),
 (20580, N'HST', N'1990-037B', N'PAY', N'Operational', N'US', N'1990-04-24', NULL, 93.9600, 28.4700, 469.000, 466.000, 28.079900, N'ORB', N'Artificial satellite (payload) from the CelesTrak SATCAT VISUAL catalogue. International designator: 1990-037B. Launched: 1990-04-24. Owner: US. Operational status: Operational. Orbit: period 93.96 min; perigee 466 km; apogee 469 km; inclination 28.47 deg. Source: https://celestrak.org/satcat/records.php?GROUP=VISUAL&FORMAT=JSON', N'https://celestrak.org/satcat/records.php?CATNR=20580'),
 (20663, N'COSMOS 2084', N'1990-055A', N'PAY', NULL, N'CIS', N'1990-06-21', NULL, 95.5700, 62.7900, 568.000, 524.000, 6.711100, N'ORB', N'Artificial satellite (payload) from the CelesTrak SATCAT VISUAL catalogue. International designator: 1990-055A. Launched: 1990-06-21. Owner: CIS. Orbit: period 95.57 min; perigee 524 km; apogee 568 km; inclination 62.79 deg. Source: https://celestrak.org/satcat/records.php?GROUP=VISUAL&FORMAT=JSON', N'https://celestrak.org/satcat/records.php?CATNR=20663'),
 (21397, N'OKEAN-3', N'1991-039A', N'PAY', NULL, N'CIS', N'1991-06-04', NULL, 95.6100, 82.5200, 559.000, 538.000, 8.213000, N'ORB', N'Artificial satellite (payload) from the CelesTrak SATCAT VISUAL catalogue. International designator: 1991-039A. Launched: 1991-06-04. Owner: CIS. Orbit: period 95.61 min; perigee 538 km; apogee 559 km; inclination 82.52 deg. Source: https://celestrak.org/satcat/records.php?GROUP=VISUAL&FORMAT=JSON', N'https://celestrak.org/satcat/records.php?CATNR=21397'),
 (21422, N'COSMOS 2151', N'1991-042A', N'PAY', NULL, N'CIS', N'1991-06-13', NULL, 95.9400, 82.5000, 573.000, 556.000, 5.669900, N'ORB', N'Artificial satellite (payload) from the CelesTrak SATCAT VISUAL catalogue. International designator: 1991-042A. Launched: 1991-06-13. Owner: CIS. Orbit: period 95.94 min; perigee 556 km; apogee 573 km; inclination 82.5 deg. Source: https://celestrak.org/satcat/records.php?GROUP=VISUAL&FORMAT=JSON', N'https://celestrak.org/satcat/records.php?CATNR=21422'),
 (21574, N'ERS-1', N'1991-050A', N'PAY', N'Nonoperational', N'ESA', N'1991-07-17', NULL, 100.0300, 98.7700, 783.000, 736.000, 10.323400, N'ORB', N'Artificial satellite (payload) from the CelesTrak SATCAT VISUAL catalogue. International designator: 1991-050A. Launched: 1991-07-17. Owner: ESA. Operational status: Nonoperational. Orbit: period 100.03 min; perigee 736 km; apogee 783 km; inclination 98.77 deg. Source: https://celestrak.org/satcat/records.php?GROUP=VISUAL&FORMAT=JSON', N'https://celestrak.org/satcat/records.php?CATNR=21574'),
 (21819, N'INTERCOSMOS 25', N'1991-086A', N'PAY', NULL, N'CIS', N'1991-12-18', NULL, 118.7600, 82.6000, 2813.000, 438.000, 7.324000, N'ORB', N'Artificial satellite (payload) from the CelesTrak SATCAT VISUAL catalogue. International designator: 1991-086A. Launched: 1991-12-18. Owner: CIS. Orbit: period 118.76 min; perigee 438 km; apogee 2813 km; inclination 82.6 deg. Source: https://celestrak.org/satcat/records.php?GROUP=VISUAL&FORMAT=JSON', N'https://celestrak.org/satcat/records.php?CATNR=21819'),
 (21949, N'USA 81', N'1992-023A', N'PAY', NULL, N'US', N'1992-04-25', NULL, 100.5300, 85.0100, 785.000, 782.000, NULL, N'ORB', N'Artificial satellite (payload) from the CelesTrak SATCAT VISUAL catalogue. International designator: 1992-023A. Launched: 1992-04-25. Owner: US. Orbit: period 100.53 min; perigee 782 km; apogee 785 km; inclination 85.01 deg. Source: https://celestrak.org/satcat/records.php?GROUP=VISUAL&FORMAT=JSON', N'https://celestrak.org/satcat/records.php?CATNR=21949'),
 (22219, N'COSMOS 2219', N'1992-076A', N'PAY', NULL, N'CIS', N'1992-11-17', NULL, 101.8300, 71.0600, 857.000, 833.000, 6.510000, N'ORB', N'Artificial satellite (payload) from the CelesTrak SATCAT VISUAL catalogue. International designator: 1992-076A. Launched: 1992-11-17. Owner: CIS. Orbit: period 101.83 min; perigee 833 km; apogee 857 km; inclination 71.06 deg. Source: https://celestrak.org/satcat/records.php?GROUP=VISUAL&FORMAT=JSON', N'https://celestrak.org/satcat/records.php?CATNR=22219'),
 (22236, N'COSMOS 2221', N'1992-080A', N'PAY', NULL, N'CIS', N'1992-11-24', NULL, 96.1900, 82.5000, 585.000, 567.000, 6.975800, N'ORB', N'Artificial satellite (payload) from the CelesTrak SATCAT VISUAL catalogue. International designator: 1992-080A. Launched: 1992-11-24. Owner: CIS. Orbit: period 96.19 min; perigee 567 km; apogee 585 km; inclination 82.5 deg. Source: https://celestrak.org/satcat/records.php?GROUP=VISUAL&FORMAT=JSON', N'https://celestrak.org/satcat/records.php?CATNR=22236'),
 (22286, N'COSMOS 2228', N'1992-094A', N'PAY', NULL, N'CIS', N'1992-12-25', NULL, 96.1200, 82.5200, 586.000, 559.000, 4.607000, N'ORB', N'Artificial satellite (payload) from the CelesTrak SATCAT VISUAL catalogue. International designator: 1992-094A. Launched: 1992-12-25. Owner: CIS. Orbit: period 96.12 min; perigee 559 km; apogee 586 km; inclination 82.52 deg. Source: https://celestrak.org/satcat/records.php?GROUP=VISUAL&FORMAT=JSON', N'https://celestrak.org/satcat/records.php?CATNR=22286'),
 (22626, N'COSMOS 2242', N'1993-024A', N'PAY', NULL, N'CIS', N'1993-04-16', NULL, 96.1700, 82.5200, 587.000, 563.000, 8.317000, N'ORB', N'Artificial satellite (payload) from the CelesTrak SATCAT VISUAL catalogue. International designator: 1993-024A. Launched: 1993-04-16. Owner: CIS. Orbit: period 96.17 min; perigee 563 km; apogee 587 km; inclination 82.52 deg. Source: https://celestrak.org/satcat/records.php?GROUP=VISUAL&FORMAT=JSON', N'https://celestrak.org/satcat/records.php?CATNR=22626'),
 (23087, N'COSMOS 2278', N'1994-023A', N'PAY', NULL, N'CIS', N'1994-04-23', NULL, 101.8100, 71.0500, 852.000, 837.000, 12.796700, N'ORB', N'Artificial satellite (payload) from the CelesTrak SATCAT VISUAL catalogue. International designator: 1994-023A. Launched: 1994-04-23. Owner: CIS. Orbit: period 101.81 min; perigee 837 km; apogee 852 km; inclination 71.05 deg. Source: https://celestrak.org/satcat/records.php?GROUP=VISUAL&FORMAT=JSON', N'https://celestrak.org/satcat/records.php?CATNR=23087'),
 (24883, N'ORBVIEW 2 (SEASTAR)', N'1997-037A', N'PAY', N'Nonoperational', N'US', N'1997-08-01', NULL, 100.3000, 98.8800, 774.000, 772.000, 2.674800, N'ORB', N'Artificial satellite (payload) from the CelesTrak SATCAT VISUAL catalogue. International designator: 1997-037A. Launched: 1997-08-01. Owner: US. Operational status: Nonoperational. Orbit: period 100.3 min; perigee 772 km; apogee 774 km; inclination 98.88 deg. Source: https://celestrak.org/satcat/records.php?GROUP=VISUAL&FORMAT=JSON', N'https://celestrak.org/satcat/records.php?CATNR=24883'),
 (25544, N'ISS (ZARYA)', N'1998-067A', N'PAY', N'Operational', N'ISS', N'1998-11-20', NULL, 92.9100, 51.6300, 422.000, 412.000, 399.052400, N'ORB', N'Artificial satellite (payload) from the CelesTrak SATCAT VISUAL catalogue. International designator: 1998-067A. Launched: 1998-11-20. Owner: ISS. Operational status: Operational. Orbit: period 92.91 min; perigee 412 km; apogee 422 km; inclination 51.63 deg. Source: https://celestrak.org/satcat/records.php?GROUP=VISUAL&FORMAT=JSON', N'https://celestrak.org/satcat/records.php?CATNR=25544'),
 (25860, N'OKEAN-O', N'1999-039A', N'PAY', NULL, N'CIS', N'1999-07-17', NULL, 97.2600, 97.9100, 629.000, 626.000, 18.374000, N'ORB', N'Artificial satellite (payload) from the CelesTrak SATCAT VISUAL catalogue. International designator: 1999-039A. Launched: 1999-07-17. Owner: CIS. Orbit: period 97.26 min; perigee 626 km; apogee 629 km; inclination 97.91 deg. Source: https://celestrak.org/satcat/records.php?GROUP=VISUAL&FORMAT=JSON', N'https://celestrak.org/satcat/records.php?CATNR=25860'),
 (25977, N'HELIOS 1B', N'1999-064A', N'PAY', N'Nonoperational', N'FR', N'1999-12-03', NULL, 96.7500, 98.1500, 604.000, 602.000, 6.756400, N'ORB', N'Artificial satellite (payload) from the CelesTrak SATCAT VISUAL catalogue. International designator: 1999-064A. Launched: 1999-12-03. Owner: FR. Operational status: Nonoperational. Orbit: period 96.75 min; perigee 602 km; apogee 604 km; inclination 98.15 deg. Source: https://celestrak.org/satcat/records.php?GROUP=VISUAL&FORMAT=JSON', N'https://celestrak.org/satcat/records.php?CATNR=25977'),
 (25994, N'TERRA', N'1999-068A', N'PAY', N'Nonoperational', N'US', N'1999-12-18', NULL, 98.4500, 97.9200, 688.000, 681.000, 12.444000, N'ORB', N'Artificial satellite (payload) from the CelesTrak SATCAT VISUAL catalogue. International designator: 1999-068A. Launched: 1999-12-18. Owner: US. Operational status: Nonoperational. Orbit: period 98.45 min; perigee 681 km; apogee 688 km; inclination 97.92 deg. Source: https://celestrak.org/satcat/records.php?GROUP=VISUAL&FORMAT=JSON', N'https://celestrak.org/satcat/records.php?CATNR=25994'),
 (26905, N'USA 160', N'2001-040A', N'PAY', N'Nonoperational', N'US', N'2001-09-08', NULL, 107.3300, 63.3700, 1607.000, 599.000, NULL, N'ORB', N'Artificial satellite (payload) from the CelesTrak SATCAT VISUAL catalogue. International designator: 2001-040A. Launched: 2001-09-08. Owner: US. Operational status: Nonoperational. Orbit: period 107.33 min; perigee 599 km; apogee 1607 km; inclination 63.37 deg. Source: https://celestrak.org/satcat/records.php?GROUP=VISUAL&FORMAT=JSON', N'https://celestrak.org/satcat/records.php?CATNR=26905'),
 (27386, N'ENVISAT', N'2002-009A', N'PAY', N'Nonoperational', N'ESA', N'2002-03-01', NULL, 100.0600, 98.4100, 762.000, 761.000, 18.597000, N'ORB', N'Artificial satellite (payload) from the CelesTrak SATCAT VISUAL catalogue. International designator: 2002-009A. Launched: 2002-03-01. Owner: ESA. Operational status: Nonoperational. Orbit: period 100.06 min; perigee 761 km; apogee 762 km; inclination 98.41 deg. Source: https://celestrak.org/satcat/records.php?GROUP=VISUAL&FORMAT=JSON', N'https://celestrak.org/satcat/records.php?CATNR=27386'),
 (27422, N'IDEFIX & ARIANE 42P R/B', N'2002-021B', N'PAY', N'Nonoperational', N'FR', N'2002-05-04', NULL, 100.6200, 98.6100, 797.000, 779.000, 7.788200, N'ORB', N'Artificial satellite (payload) from the CelesTrak SATCAT VISUAL catalogue. International designator: 2002-021B. Launched: 2002-05-04. Owner: FR. Operational status: Nonoperational. Orbit: period 100.62 min; perigee 779 km; apogee 797 km; inclination 98.61 deg. Source: https://celestrak.org/satcat/records.php?GROUP=VISUAL&FORMAT=JSON', N'https://celestrak.org/satcat/records.php?CATNR=27422'),
 (27424, N'AQUA', N'2002-022A', N'PAY', N'Operational', N'US', N'2002-05-04', NULL, 98.4800, 98.4500, 687.000, 685.000, 7.841900, N'ORB', N'Artificial satellite (payload) from the CelesTrak SATCAT VISUAL catalogue. International designator: 2002-022A. Launched: 2002-05-04. Owner: US. Operational status: Operational. Orbit: period 98.48 min; perigee 685 km; apogee 687 km; inclination 98.45 deg. Source: https://celestrak.org/satcat/records.php?GROUP=VISUAL&FORMAT=JSON', N'https://celestrak.org/satcat/records.php?CATNR=27424'),
 (27597, N'MIDORI II (ADEOS-II)', N'2002-056A', N'PAY', N'Nonoperational', N'JPN', N'2002-12-14', NULL, 100.7400, 98.8200, 794.000, 793.000, 17.287000, N'ORB', N'Artificial satellite (payload) from the CelesTrak SATCAT VISUAL catalogue. International designator: 2002-056A. Launched: 2002-12-14. Owner: JPN. Operational status: Nonoperational. Orbit: period 100.74 min; perigee 793 km; apogee 794 km; inclination 98.82 deg. Source: https://celestrak.org/satcat/records.php?GROUP=VISUAL&FORMAT=JSON', N'https://celestrak.org/satcat/records.php?CATNR=27597'),
 (28931, N'ALOS (DAICHI)', N'2006-002A', N'PAY', N'Nonoperational', N'JPN', N'2006-01-24', NULL, 97.9300, 98.1600, 661.000, 658.000, 13.593000, N'ORB', N'Artificial satellite (payload) from the CelesTrak SATCAT VISUAL catalogue. International designator: 2006-002A. Launched: 2006-01-24. Owner: JPN. Operational status: Nonoperational. Orbit: period 97.93 min; perigee 658 km; apogee 661 km; inclination 98.16 deg. Source: https://celestrak.org/satcat/records.php?GROUP=VISUAL&FORMAT=JSON', N'https://celestrak.org/satcat/records.php?CATNR=28931'),
 (29228, N'RESURS-DK 1', N'2006-021A', N'PAY', N'Partially operational', N'CIS', N'2006-06-15', NULL, 95.1200, 69.9300, 527.000, 522.000, 8.765700, N'ORB', N'Artificial satellite (payload) from the CelesTrak SATCAT VISUAL catalogue. International designator: 2006-021A. Launched: 2006-06-15. Owner: CIS. Operational status: Partially operational. Orbit: period 95.12 min; perigee 522 km; apogee 527 km; inclination 69.93 deg. Source: https://celestrak.org/satcat/records.php?GROUP=VISUAL&FORMAT=JSON', N'https://celestrak.org/satcat/records.php?CATNR=29228'),
 (31598, N'COSMO-SKYMED 1', N'2007-023A', N'PAY', N'Operational', N'IT', N'2007-06-08', NULL, 96.1400, 97.8700, 575.000, 572.000, 4.682000, N'ORB', N'Artificial satellite (payload) from the CelesTrak SATCAT VISUAL catalogue. International designator: 2007-023A. Launched: 2007-06-08. Owner: IT. Operational status: Operational. Orbit: period 96.14 min; perigee 572 km; apogee 575 km; inclination 97.87 deg. Source: https://celestrak.org/satcat/records.php?GROUP=VISUAL&FORMAT=JSON', N'https://celestrak.org/satcat/records.php?CATNR=31598'),
 (31792, N'COSMOS 2428', N'2007-029A', N'PAY', N'Operational', N'CIS', N'2007-06-29', NULL, 101.9100, 70.9400, 857.000, 842.000, 6.483900, N'ORB', N'Artificial satellite (payload) from the CelesTrak SATCAT VISUAL catalogue. International designator: 2007-029A. Launched: 2007-06-29. Owner: CIS. Operational status: Operational. Orbit: period 101.91 min; perigee 842 km; apogee 857 km; inclination 70.94 deg. Source: https://celestrak.org/satcat/records.php?GROUP=VISUAL&FORMAT=JSON', N'https://celestrak.org/satcat/records.php?CATNR=31792'),
 (33504, N'KORONAS-FOTON', N'2009-003A', N'PAY', N'Nonoperational', N'CIS', N'2009-01-30', NULL, 92.9300, 82.4300, 423.000, 412.000, 4.182300, N'ORB', N'Artificial satellite (payload) from the CelesTrak SATCAT VISUAL catalogue. International designator: 2009-003A. Launched: 2009-01-30. Owner: CIS. Operational status: Nonoperational. Orbit: period 92.93 min; perigee 412 km; apogee 423 km; inclination 82.43 deg. Source: https://celestrak.org/satcat/records.php?GROUP=VISUAL&FORMAT=JSON', N'https://celestrak.org/satcat/records.php?CATNR=33504'),
 (39358, N'SHIJIAN-16 (SJ-16)', N'2013-057A', N'PAY', N'Operational', N'PRC', N'2013-10-25', NULL, 96.4500, 74.9700, 599.000, 578.000, 8.272300, N'ORB', N'Artificial satellite (payload) from the CelesTrak SATCAT VISUAL catalogue. International designator: 2013-057A. Launched: 2013-10-25. Owner: PRC. Operational status: Operational. Orbit: period 96.45 min; perigee 578 km; apogee 599 km; inclination 74.97 deg. Source: https://celestrak.org/satcat/records.php?GROUP=VISUAL&FORMAT=JSON', N'https://celestrak.org/satcat/records.php?CATNR=39358'),
 (39766, N'ALOS-2', N'2014-029A', N'PAY', N'Operational', N'JPN', N'2014-05-24', NULL, 97.3300, 97.9200, 632.000, 630.000, 4.096000, N'ORB', N'Artificial satellite (payload) from the CelesTrak SATCAT VISUAL catalogue. International designator: 2014-029A. Launched: 2014-05-24. Owner: JPN. Operational status: Operational. Orbit: period 97.33 min; perigee 630 km; apogee 632 km; inclination 97.92 deg. Source: https://celestrak.org/satcat/records.php?GROUP=VISUAL&FORMAT=JSON', N'https://celestrak.org/satcat/records.php?CATNR=39766'),
 (41038, N'YAOGAN-29', N'2015-069A', N'PAY', N'Operational', N'PRC', N'2015-11-26', NULL, 97.0900, 97.9900, 621.000, 618.000, 5.027900, N'ORB', N'Artificial satellite (payload) from the CelesTrak SATCAT VISUAL catalogue. International designator: 2015-069A. Launched: 2015-11-26. Owner: PRC. Operational status: Operational. Orbit: period 97.09 min; perigee 618 km; apogee 621 km; inclination 97.99 deg. Source: https://celestrak.org/satcat/records.php?GROUP=VISUAL&FORMAT=JSON', N'https://celestrak.org/satcat/records.php?CATNR=41038'),
 (41337, N'ASTRO-H (HITOMI)', N'2016-012A', N'PAY', N'Nonoperational', N'JPN', N'2016-02-17', NULL, 95.2900, 31.0000, 539.000, 526.000, 6.164900, N'ORB', N'Artificial satellite (payload) from the CelesTrak SATCAT VISUAL catalogue. International designator: 2016-012A. Launched: 2016-02-17. Owner: JPN. Operational status: Nonoperational. Orbit: period 95.29 min; perigee 526 km; apogee 539 km; inclination 31 deg. Source: https://celestrak.org/satcat/records.php?GROUP=VISUAL&FORMAT=JSON', N'https://celestrak.org/satcat/records.php?CATNR=41337'),
 (42758, N'HXMT (HUIYAN)', N'2017-034A', N'PAY', N'Operational', N'PRC', N'2017-06-15', NULL, 94.7400, 43.0100, 529.000, 484.000, NULL, N'ORB', N'Artificial satellite (payload) from the CelesTrak SATCAT VISUAL catalogue. International designator: 2017-034A. Launched: 2017-06-15. Owner: PRC. Operational status: Operational. Orbit: period 94.74 min; perigee 484 km; apogee 529 km; inclination 43.01 deg. Source: https://celestrak.org/satcat/records.php?GROUP=VISUAL&FORMAT=JSON', N'https://celestrak.org/satcat/records.php?CATNR=42758'),
 (43641, N'SAOCOM 1A', N'2018-076A', N'PAY', N'Operational', N'ARGN', N'2018-10-08', NULL, 97.1600, 97.8800, 624.000, 622.000, NULL, N'ORB', N'Artificial satellite (payload) from the CelesTrak SATCAT VISUAL catalogue. International designator: 2018-076A. Launched: 2018-10-08. Owner: ARGN. Operational status: Operational. Orbit: period 97.16 min; perigee 622 km; apogee 624 km; inclination 97.88 deg. Source: https://celestrak.org/satcat/records.php?GROUP=VISUAL&FORMAT=JSON', N'https://celestrak.org/satcat/records.php?CATNR=43641'),
 (46265, N'SAOCOM 1B', N'2020-059A', N'PAY', N'Operational', N'ARGN', N'2020-08-30', NULL, 97.1600, 97.8800, 624.000, 622.000, NULL, N'ORB', N'Artificial satellite (payload) from the CelesTrak SATCAT VISUAL catalogue. International designator: 2020-059A. Launched: 2020-08-30. Owner: ARGN. Operational status: Operational. Orbit: period 97.16 min; perigee 622 km; apogee 624 km; inclination 97.88 deg. Source: https://celestrak.org/satcat/records.php?GROUP=VISUAL&FORMAT=JSON', N'https://celestrak.org/satcat/records.php?CATNR=46265'),
 (48274, N'CSS (TIANHE)', N'2021-035A', N'PAY', N'Operational', N'PRC', N'2021-04-29', NULL, 92.3500, 41.4700, 393.000, 386.000, NULL, N'ORB', N'Artificial satellite (payload) from the CelesTrak SATCAT VISUAL catalogue. International designator: 2021-035A. Launched: 2021-04-29. Owner: PRC. Operational status: Operational. Orbit: period 92.35 min; perigee 386 km; apogee 393 km; inclination 41.47 deg. Source: https://celestrak.org/satcat/records.php?GROUP=VISUAL&FORMAT=JSON', N'https://celestrak.org/satcat/records.php?CATNR=48274'),
 (48865, N'COSMOS 2550', N'2021-056A', N'PAY', N'Operational', N'CIS', N'2021-06-25', NULL, 93.8800, 67.1400, 470.000, 459.000, NULL, N'ORB', N'Artificial satellite (payload) from the CelesTrak SATCAT VISUAL catalogue. International designator: 2021-056A. Launched: 2021-06-25. Owner: CIS. Operational status: Operational. Orbit: period 93.88 min; perigee 459 km; apogee 470 km; inclination 67.14 deg. Source: https://celestrak.org/satcat/records.php?GROUP=VISUAL&FORMAT=JSON', N'https://celestrak.org/satcat/records.php?CATNR=48865'),
 (57800, N'XRISM', N'2023-137A', N'PAY', N'Operational', N'JPN', N'2023-09-06', NULL, 95.1300, 31.0000, 530.000, 520.000, NULL, N'ORB', N'Artificial satellite (payload) from the CelesTrak SATCAT VISUAL catalogue. International designator: 2023-137A. Launched: 2023-09-06. Owner: JPN. Operational status: Operational. Orbit: period 95.13 min; perigee 520 km; apogee 530 km; inclination 31 deg. Source: https://celestrak.org/satcat/records.php?GROUP=VISUAL&FORMAT=JSON', N'https://celestrak.org/satcat/records.php?CATNR=57800'),
 (59588, N'ACS3', N'2024-077B', N'PAY', N'Operational', N'US', N'2024-04-23', NULL, 102.7300, 97.3300, 979.000, 797.000, NULL, N'ORB', N'Artificial satellite (payload) from the CelesTrak SATCAT VISUAL catalogue. International designator: 2024-077B. Launched: 2024-04-23. Owner: US. Operational status: Operational. Orbit: period 102.73 min; perigee 797 km; apogee 979 km; inclination 97.33 deg. Source: https://celestrak.org/satcat/records.php?GROUP=VISUAL&FORMAT=JSON', N'https://celestrak.org/satcat/records.php?CATNR=59588'),
 (61045, N'SPACEMOBILE-003', N'2024-163A', N'PAY', N'Operational', N'US', N'2024-09-12', NULL, 94.7500, 52.9700, 508.000, 506.000, NULL, N'ORB', N'Artificial satellite (payload) from the CelesTrak SATCAT VISUAL catalogue. International designator: 2024-163A. Launched: 2024-09-12. Owner: US. Operational status: Operational. Orbit: period 94.75 min; perigee 506 km; apogee 508 km; inclination 52.97 deg. Source: https://celestrak.org/satcat/records.php?GROUP=VISUAL&FORMAT=JSON', N'https://celestrak.org/satcat/records.php?CATNR=61045'),
 (61046, N'SPACEMOBILE-005', N'2024-163B', N'PAY', N'Operational', N'US', N'2024-09-12', NULL, 94.7500, 52.9700, 510.000, 502.000, NULL, N'ORB', N'Artificial satellite (payload) from the CelesTrak SATCAT VISUAL catalogue. International designator: 2024-163B. Launched: 2024-09-12. Owner: US. Operational status: Operational. Orbit: period 94.75 min; perigee 502 km; apogee 510 km; inclination 52.97 deg. Source: https://celestrak.org/satcat/records.php?GROUP=VISUAL&FORMAT=JSON', N'https://celestrak.org/satcat/records.php?CATNR=61046'),
 (61047, N'SPACEMOBILE-001', N'2024-163C', N'PAY', N'Operational', N'US', N'2024-09-12', NULL, 94.7500, 52.9700, 509.000, 504.000, NULL, N'ORB', N'Artificial satellite (payload) from the CelesTrak SATCAT VISUAL catalogue. International designator: 2024-163C. Launched: 2024-09-12. Owner: US. Operational status: Operational. Orbit: period 94.75 min; perigee 504 km; apogee 509 km; inclination 52.97 deg. Source: https://celestrak.org/satcat/records.php?GROUP=VISUAL&FORMAT=JSON', N'https://celestrak.org/satcat/records.php?CATNR=61047'),
 (61048, N'SPACEMOBILE-002', N'2024-163D', N'PAY', N'Operational', N'US', N'2024-09-12', NULL, 94.7400, 52.9800, 508.000, 504.000, NULL, N'ORB', N'Artificial satellite (payload) from the CelesTrak SATCAT VISUAL catalogue. International designator: 2024-163D. Launched: 2024-09-12. Owner: US. Operational status: Operational. Orbit: period 94.74 min; perigee 504 km; apogee 508 km; inclination 52.98 deg. Source: https://celestrak.org/satcat/records.php?GROUP=VISUAL&FORMAT=JSON', N'https://celestrak.org/satcat/records.php?CATNR=61048'),
 (61049, N'SPACEMOBILE-004', N'2024-163E', N'PAY', N'Operational', N'US', N'2024-09-12', NULL, 94.7400, 52.9700, 510.000, 503.000, NULL, N'ORB', N'Artificial satellite (payload) from the CelesTrak SATCAT VISUAL catalogue. International designator: 2024-163E. Launched: 2024-09-12. Owner: US. Operational status: Operational. Orbit: period 94.74 min; perigee 503 km; apogee 510 km; inclination 52.97 deg. Source: https://celestrak.org/satcat/records.php?GROUP=VISUAL&FORMAT=JSON', N'https://celestrak.org/satcat/records.php?CATNR=61049'),
 (63772, N'BIOMASS', N'2025-090A', N'PAY', N'Operational', N'ESA', N'2025-04-29', NULL, 98.1200, 98.0700, 670.000, 668.000, NULL, N'ORB', N'Artificial satellite (payload) from the CelesTrak SATCAT VISUAL catalogue. International designator: 2025-090A. Launched: 2025-04-29. Owner: ESA. Operational status: Operational. Orbit: period 98.12 min; perigee 668 km; apogee 670 km; inclination 98.07 deg. Source: https://celestrak.org/satcat/records.php?GROUP=VISUAL&FORMAT=JSON', N'https://celestrak.org/satcat/records.php?CATNR=63772'),
 (66515, N'SZ-21 MODULE', N'2025-246C', N'PAY', N'Operational', N'PRC', N'2025-10-31', NULL, 89.3300, 41.4600, 250.000, 233.000, NULL, N'ORB', N'Artificial satellite (payload) from the CelesTrak SATCAT VISUAL catalogue. International designator: 2025-246C. Launched: 2025-10-31. Owner: PRC. Operational status: Operational. Orbit: period 89.33 min; perigee 233 km; apogee 250 km; inclination 41.46 deg. Source: https://celestrak.org/satcat/records.php?GROUP=VISUAL&FORMAT=JSON', N'https://celestrak.org/satcat/records.php?CATNR=66515'),
 (67232, N'SPACEMOBILE-006', N'2025-309A', N'PAY', N'Operational', N'US', N'2025-12-24', NULL, 94.7800, 52.9900, 515.000, 501.000, NULL, N'ORB', N'Artificial satellite (payload) from the CelesTrak SATCAT VISUAL catalogue. International designator: 2025-309A. Launched: 2025-12-24. Owner: US. Operational status: Operational. Orbit: period 94.78 min; perigee 501 km; apogee 515 km; inclination 52.99 deg. Source: https://celestrak.org/satcat/records.php?GROUP=VISUAL&FORMAT=JSON', N'https://celestrak.org/satcat/records.php?CATNR=67232'),
 (69589, N'SPACEMOBILE-008', N'2026-139A', N'PAY', N'Operational', N'US', N'2026-06-17', NULL, 95.1600, 52.9900, 530.000, 523.000, NULL, N'ORB', N'Artificial satellite (payload) from the CelesTrak SATCAT VISUAL catalogue. International designator: 2026-139A. Launched: 2026-06-17. Owner: US. Operational status: Operational. Orbit: period 95.16 min; perigee 523 km; apogee 530 km; inclination 52.99 deg. Source: https://celestrak.org/satcat/records.php?GROUP=VISUAL&FORMAT=JSON', N'https://celestrak.org/satcat/records.php?CATNR=69589'),
 (69590, N'SPACEMOBILE-009', N'2026-139B', N'PAY', N'Operational', N'US', N'2026-06-17', NULL, 95.1700, 52.9900, 530.000, 523.000, NULL, N'ORB', N'Artificial satellite (payload) from the CelesTrak SATCAT VISUAL catalogue. International designator: 2026-139B. Launched: 2026-06-17. Owner: US. Operational status: Operational. Orbit: period 95.17 min; perigee 523 km; apogee 530 km; inclination 52.99 deg. Source: https://celestrak.org/satcat/records.php?GROUP=VISUAL&FORMAT=JSON', N'https://celestrak.org/satcat/records.php?CATNR=69590'),
 (69591, N'SPACEMOBILE-010', N'2026-139C', N'PAY', N'Operational', N'US', N'2026-06-17', NULL, 95.1700, 52.9900, 531.000, 523.000, NULL, N'ORB', N'Artificial satellite (payload) from the CelesTrak SATCAT VISUAL catalogue. International designator: 2026-139C. Launched: 2026-06-17. Owner: US. Operational status: Operational. Orbit: period 95.17 min; perigee 523 km; apogee 531 km; inclination 52.99 deg. Source: https://celestrak.org/satcat/records.php?GROUP=VISUAL&FORMAT=JSON', N'https://celestrak.org/satcat/records.php?CATNR=69591');
GO

DECLARE @tSatellite INT = (SELECT BodyTypeID FROM dbo.BodyType WHERE TypeName=N'Artificial Satellite');
DECLARE @maxBodyID BIGINT = ISNULL((SELECT MAX(BodyID) FROM dbo.CelestialBody), 0);
DECLARE @Inserted TABLE (BodyID BIGINT NOT NULL PRIMARY KEY, Name NVARCHAR(100) NOT NULL);

SET IDENTITY_INSERT dbo.CelestialBody ON;
;WITH Ranked AS (
    SELECT s.*, ROW_NUMBER() OVER (PARTITION BY s.NoradCatalogID ORDER BY s.NoradCatalogID) AS rn
    FROM #SatelliteImport AS s
)
INSERT INTO dbo.CelestialBody (BodyID, Name, BodyTypeID, DiscoveredBy, DiscoveryYear, Description)
OUTPUT INSERTED.BodyID, INSERTED.Name INTO @Inserted
SELECT @maxBodyID + ROW_NUMBER() OVER (ORDER BY r.NoradCatalogID),
       r.Name, @tSatellite, r.OwnerCode, YEAR(r.LaunchDate), r.Description
FROM Ranked AS r
WHERE r.rn = 1
  AND NOT EXISTS (SELECT 1 FROM dbo.CelestialBody AS cb WHERE cb.Name = r.Name)
  AND NOT EXISTS (SELECT 1 FROM dbo.Satellite AS sat WHERE sat.NoradCatalogID = r.NoradCatalogID);
SET IDENTITY_INSERT dbo.CelestialBody OFF;

INSERT INTO dbo.Satellite (BodyID, NoradCatalogID, InternationalDesignator, ObjectType, OperationalStatus, OwnerCode, LaunchDate, DecayDate, PeriodMinutes, InclinationDeg, ApogeeKm, PerigeeKm, RadarCrossSectionM2, OrbitType, SourceUrl)
SELECT i.BodyID, s.NoradCatalogID, s.InternationalDesignator, s.ObjectType, s.OperationalStatus,
       s.OwnerCode, s.LaunchDate, s.DecayDate, s.PeriodMinutes, s.InclinationDeg,
       s.ApogeeKm, s.PerigeeKm, s.RadarCrossSectionM2, s.OrbitType, s.SourceUrl
FROM @Inserted AS i
JOIN #SatelliteImport AS s ON s.Name = i.Name;

DROP TABLE #SatelliteImport;
GO
PRINT 'Artificial satellites from CelesTrak SATCAT VISUAL imported.';
GO

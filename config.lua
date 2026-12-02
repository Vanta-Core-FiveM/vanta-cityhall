Config = Config or {}

-- vanta-target interactions on the clerks (default). `setr UseTarget false` uses [E] prompts instead.
Config.UseTarget = GetConvar('UseTarget', 'true') ~= 'false' and GetResourceState('vanta-target') ~= 'missing'

-- How close (metres) to a city hall or driving school a player must be. Checked on the server.
Config.MaxDistance = 10.0

-- Seconds a player must wait between purchases, between job changes, and between driving lesson requests.
Config.Cooldowns = {
    purchase = 2,
    job = 10,
    lessons = 120,
}

-- Licences and IDs are paid with this account ('cash' or 'bank').
Config.PayWith = 'cash'

-- Jobs anyone can take at the job centre (job name = grade). Other jobs are hired by their boss.
-- Keep in step with vanta-phone's Config.Jobs.SelfService so the Jobs app and city hall offer the same list.
-- Each job must exist in vanta-core/shared/jobs.lua; ones that don't are skipped.
Config.SelfServiceJobs = {
    unemployed = 0,
    taxi = 0,
    tow = 0,
    trucker = 0,
    garbage = 0,
    bus = 0,
    reporter = 0,
    hotdog = 0,
}

Config.Cityhalls = {
    { -- Cityhall 1
        label = 'City Services',
        coords = vec3(-265.0, -963.6, 31.2),
        showBlip = true,
        blipData = {
            sprite = 487,
            display = 4,
            scale = 0.65,
            colour = 0,
            title = 'City Services'
        },
        -- item = { label, cost, metadata }: `metadata` is the key in the character's 'licences' metadata
        -- that must be true before the item can be bought (driver: driving school, weapon: police).
        licenses = {
            ['id_card'] = {
                label = 'ID Card',
                cost = 50,
            },
            ['driver_license'] = {
                label = 'Driver License',
                cost = 50,
                metadata = 'driver'
            },
            ['weaponlicense'] = {
                label = 'Weapon License',
                cost = 50,
                metadata = 'weapon'
            },
        }
    },
}

Config.DrivingSchools = {
    { -- Driving School 1
        label = 'Driving School',
        coords = vec3(240.3, -1379.89, 33.74),
        showBlip = true,
        blipData = {
            sprite = 225,
            display = 4,
            scale = 0.65,
            colour = 3,
            title = 'Driving School'
        },
        -- Citizen IDs of the instructors. They get the lesson requests and can use /drivinglicense.
        instructors = {
            'DJD56142',
            'DXT09752',
            'SRI85140',
        }
    },
}

Config.Peds = {
    -- Cityhall Ped
    {
        model = 'a_m_m_hasjew_01',
        coords = vec4(-262.79, -964.18, 30.22, 181.71),
        scenario = 'WORLD_HUMAN_STAND_MOBILE',
        cityhall = true,
        zoneOptions = { -- Used for when UseTarget is false
            length = 3.0,
            width = 3.0,
        }
    },
    -- Driving School Ped
    {
        model = 'a_m_m_eastsa_02',
        coords = vec4(240.91, -1379.2, 32.74, 138.96),
        scenario = 'WORLD_HUMAN_STAND_MOBILE',
        drivingschool = true,
        zoneOptions = { -- Used for when UseTarget is false
            length = 3.0,
            width = 3.0
        }
    }
}

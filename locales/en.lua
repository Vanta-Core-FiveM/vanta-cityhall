local Translations = {
    error = {
        error = 'Something went wrong',
        not_in_range = 'Too far from the city hall',
        not_in_range_school = 'Too far from the driving school',
        not_allowed = "You don't have permission for this licence yet",
        no_money = "You don't have enough money, you need $%{cost}",
        inventory_full = "You can't carry that",
        too_fast = 'Slow down a moment',
        same_job = 'You already have this job',
        lessons_wait = 'You already asked for lessons, an instructor will contact you',
        not_instructor = 'Only driving instructors can do that',
        not_online = 'Player not online',
        too_far = 'The student must be next to you',
        already_licensed = 'This person already has permission for a driver licence',
    },
    success = {
        received_license = 'You have received your %{value} for $%{cost}',
        lessons_sent = 'The driving instructors have been told, they will contact you',
        passed = 'You have passed! Pick up your driver licence at the city hall',
        granted = 'Player %{id} can now get a driver licence',
    },
    info = {
        bilp_text = 'City Services',
        open_cityhall = '[E] City Hall',
        take_lessons = '[E] Take Driving Lessons',
        target_cityhall = 'Open City Hall',
        target_lessons = 'Take Driving Lessons',
        new_job = 'Congratulations on your new job! (%{job})',
        lessons_request = '%{firstname} %{lastname} wants driving lessons. Phone: %{phone}',
        lessons_text = 'Driving lessons request: %{firstname} %{lastname} would like lessons. Call them on %{phone}.',
        id_card = 'ID Card',
        driver_license = 'Drivers License',
        weaponlicense = 'Firearms License',
    },
    commands = {
        drivinglicense = 'Give a driver licence to a student next to you (instructors)',
        player_id = 'ID of the player',
    },
}

Lang = Lang or Locale:new({
    phrases = Translations,
    warnOnMissing = true
})

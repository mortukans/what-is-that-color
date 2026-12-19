import Foundation

/// Curated, plain-English colour names for measured colours. Hand-picked so every name is something a person
/// would actually say (no novelty names), with light / mid / dark entries in each family so the closest match
/// (CIEDE2000) stays close. Values are representative, not a standard: the HEX shown is always the measured one.
enum ColorNames {
    static let all: [(String, String)] = [
        // Whites and off-whites
        ("Pure White", "#FFFFFF"), ("Snow", "#FBFAF7"), ("Cool White", "#F2F5F7"), ("Paper White", "#F5F3EE"),
        ("Ivory", "#FFFDF0"), ("Warm Ivory", "#F3E9D7"), ("Cream", "#F6EDD3"), ("Eggshell", "#EFE8D8"),
        ("Linen", "#EEE5D8"), ("Alabaster", "#ECE8DF"), ("Porcelain", "#E9EDEE"), ("Pearl", "#E8E4DC"), ("Sail White", "#F7F4EE"),
        // Grays, cool to warm
        ("Silver", "#C4C7CA"), ("Light Gray", "#D3D3D3"), ("Dove Gray", "#B8B4AE"), ("Fog", "#C9CDCE"),
        ("Cloud Gray", "#BFC3C6"), ("Ash", "#A9A9A4"), ("Pewter", "#8E9294"), ("Stone Gray", "#8A877F"),
        ("Concrete Gray", "#787878"), ("Steel Gray", "#6E7479"), ("Warm Gray", "#8B847B"), ("Slate Gray", "#5F6A72"),
        ("Iron Gray", "#55585C"), ("Graphite", "#4A4D52"), ("Gunmetal", "#3B4146"), ("Charcoal", "#2B2D31"),
        ("Warm Charcoal", "#36312D"), ("Smoke", "#73706D"), ("Greige", "#A39B91"),
        // Blacks
        ("Near Black", "#111113"), ("Jet Black", "#0B0B0C"), ("Soft Black", "#1E1E20"), ("Ink Black", "#141A22"),
        ("Brown Black", "#1F1814"),
        // Beiges, tans, taupes
        ("Bone", "#E3DACB"), ("Parchment", "#E8DCC0"), ("Oat", "#D9CBB2"), ("Biscuit", "#D8C3A0"),
        ("Beige", "#D7C6A9"), ("Sand", "#D2BC94"), ("Wheat", "#E0C9A0"), ("Khaki", "#BFAF86"),
        ("Light Tan", "#D2B48C"), ("Tan", "#C2A27C"), ("Muted Tan", "#B7A184"), ("Sandstone", "#B9A285"),
        ("Stone", "#B3A897"), ("Warm Taupe", "#A99583"), ("Taupe", "#8F8073"), ("Mushroom", "#A59A8E"),
        ("Dark Taupe", "#6E6158"), ("Fawn", "#C19A6B"), ("Camel", "#B98B5B"), ("Driftwood", "#9C8B78"),
        ("Putty", "#C8BBA4"), ("Latte", "#C4A98A"), ("Clay", "#B08A6E"),
        // Browns
        ("Caramel", "#B07A45"), ("Toffee", "#9A6A3F"), ("Cinnamon", "#A0592E"), ("Rust", "#A84B26"),
        ("Copper", "#B66A3C"), ("Chestnut", "#7F4630"), ("Mahogany", "#6B2F24"), ("Walnut", "#5E4433"),
        ("Cocoa", "#7A5440"), ("Mocha", "#6F5446"), ("Coffee", "#5B4232"), ("Chocolate", "#5A3826"),
        ("Dark Chocolate", "#3D2A20"), ("Espresso", "#372923"), ("Umber", "#6A4B34"), ("Sepia", "#704C33"),
        ("Hazelnut", "#8D6A4C"), ("Saddle Brown", "#8B5A2B"), ("Oak", "#A67C52"), ("Bronze", "#8C6B3E"),
        ("Coffee Brown", "#4B3A2F"), ("Olive Brown", "#645337"),
        // Reds
        ("Cherry Red", "#B3192C"), ("Scarlet", "#E0241B"), ("Bright Red", "#E8262B"), ("Tomato Red", "#C54B36"),
        ("Crimson", "#B01E3B"), ("Brick", "#9C3B2A"), ("Brick Red", "#B0412E"), ("Burgundy", "#6D1F2E"),
        ("Wine", "#5E1C2B"), ("Oxblood", "#4E1A1D"), ("Maroon", "#6A1E1E"), ("Ruby", "#9B1B3A"),
        ("Rosewood", "#7A3B3B"), ("Faded Red", "#B5655E"), ("Dusty Red", "#A35A52"), ("Raspberry", "#B5245A"),
        // Pinks
        ("Blush", "#F2B8C6"), ("Baby Pink", "#F6CED6"), ("Pale Pink", "#F4DADB"), ("Rose", "#C9677C"),
        ("Dusty Rose", "#C08A8E"), ("Old Rose", "#B0767A"), ("Salmon", "#F08C78"), ("Coral Pink", "#F4877A"),
        ("Hot Pink", "#E0297A"), ("Bubblegum", "#F27EB2"), ("Fuchsia", "#D11E8E"), ("Magenta", "#C8247E"),
        ("Mauve", "#A87C8E"), ("Dusty Mauve", "#9D7F86"), ("Rosy Beige", "#D5B5A8"), ("Nude", "#E0BFA8"),
        ("Powder Pink", "#EBC3C8"), ("Flamingo", "#EF8FA8"), ("Watermelon", "#E5566A"), ("Berry", "#8E2453"),
        // Oranges and peaches
        ("Coral", "#F07A62"), ("Terracotta", "#C8653F"), ("Burnt Orange", "#C9601C"), ("Tangerine", "#F28C28"),
        ("Bright Orange", "#F26B1D"), ("Pumpkin", "#E2731F"), ("Apricot", "#F5B07A"), ("Peach", "#F6C3A1"),
        ("Light Peach", "#F8D9C2"), ("Melon", "#F6A889"), ("Burnt Sienna", "#A9542F"), ("Ginger", "#C2702F"),
        ("Persimmon", "#E0582F"), ("Dusty Orange", "#D08A5C"), ("Sandy Orange", "#E3A36F"),
        // Yellows and golds
        ("Amber", "#F2A93B"), ("Mustard", "#D3A72C"), ("Lemon", "#F4DA4A"), ("Butter", "#F4E3A1"),
        ("Golden Yellow", "#F2C12E"), ("Sunflower", "#F5B91C"), ("Canary", "#F8E45C"), ("Pale Yellow", "#F7EDB5"),
        ("Vanilla", "#F3E5B9"), ("Honey", "#D9A441"), ("Gold", "#C9A227"), ("Ochre", "#C0882F"),
        ("Dark Mustard", "#A9852A"), ("Straw", "#E2CF8A"), ("Champagne", "#E9D9B6"), ("Brass", "#B39246"),
        ("Antique Gold", "#A88A4E"),
        // Greens
        ("Olive", "#7C7A33"), ("Dark Olive", "#55532A"), ("Olive Drab", "#6B6B3A"), ("Moss", "#5E7A3A"),
        ("Leaf Green", "#3F8F3A"), ("Grass Green", "#56A543"), ("Forest", "#2F5E2A"), ("Bottle Green", "#1F4A35"),
        ("Hunter Green", "#2E4A37"), ("Emerald", "#1F9A62"), ("Kelly Green", "#2BA84A"), ("Lime", "#A6D13A"),
        ("Chartreuse", "#C3DB3A"), ("Pistachio", "#B5CF92"), ("Mint", "#A8DCC0"), ("Pale Mint", "#D3EEDF"),
        ("Sage", "#9DB59A"), ("Dusty Sage", "#A3AE95"), ("Eucalyptus", "#7E9C8A"), ("Seafoam", "#9FD8C4"),
        ("Jade", "#3FA27E"), ("Pine", "#2D5A47"), ("Fern", "#5F8A52"), ("Avocado", "#6F7F2E"),
        ("Khaki Green", "#8A8A5C"), ("Army Green", "#4B5320"), ("Celadon", "#B4CFB0"), ("Pale Weathered Copper Patina Green", "#8FB8A5"),
        ("Spring Green", "#7BCB72"), ("Deep Green", "#1F3D2B"), ("Lichen", "#A8B08A"), ("Mossy Gray", "#8A8F7A"),
        // Teals and cyans
        ("Teal", "#22777A"), ("Dark Teal", "#16494D"), ("Aqua", "#5FC6C9"), ("Turquoise", "#38B8B0"),
        ("Cyan", "#2AB7D8"), ("Peacock", "#1E6E78"), ("Petrol", "#1F5663"), ("Duck Egg", "#B7D6D0"),
        ("Sea Glass", "#A5CFC6"), ("Spruce", "#2F5650"), ("Dusty Teal", "#5E8D8B"),
        // Blues
        ("Sky Blue", "#8EC5EA"), ("Powder Blue", "#BCD6E6"), ("Baby Blue", "#A9CFEF"), ("Ice Blue", "#DCEAF2"),
        ("Bay Blue", "#426B83"), ("Morning Mist", "#A9C6D3"), ("Denim", "#4F6F99"), ("Faded Denim", "#7D93B2"),
        ("Cobalt", "#2C4FA8"), ("Royal Blue", "#2F55C9"), ("Bright Blue", "#2F7CE0"), ("Azure", "#3A8FD8"),
        ("Cornflower", "#6E93DB"), ("Periwinkle", "#9AA6E0"), ("Steel Blue", "#4A7099"), ("Dusty Blue", "#7C98AB"),
        ("Slate Blue", "#5A6E8C"), ("Navy", "#1C2A4A"), ("Dark Navy", "#141C30"), ("Midnight", "#121A2E"),
        ("Indigo", "#2E2F6E"), ("Ultramarine", "#2A3BAE"), ("Sapphire", "#1F4E8C"), ("Prussian Blue", "#1D3650"),
        ("Ocean Blue", "#1F6FA0"), ("Air Force Blue", "#5D88A8"), ("Blue Gray", "#6F8293"), ("Storm Blue", "#4A5B6C"),
        // Purples
        ("Lavender", "#B9A8D8"), ("Pale Lavender", "#DDD3EC"), ("Lilac", "#C3A6D6"), ("Wisteria", "#A895CF"),
        ("Violet", "#7B4BB8"), ("Purple", "#6A2FA0"), ("Royal Purple", "#5A2D8C"), ("Plum", "#6B2E5E"),
        ("Aubergine", "#3E2338"), ("Eggplant", "#4A2A4A"), ("Grape", "#5B3A7A"), ("Amethyst", "#9566C2"),
        ("Orchid", "#B02BB5"), ("Heather", "#9C8AA5"), ("Dusty Lilac", "#A99AB4"), ("Dusty Purple", "#7D6587"),
        ("Muted Violet", "#6E5C86"), ("Mulberry", "#7A2E57"), ("Lavender Gray", "#A8A3B8"),
        // Vivid, screen-bright colours
        ("Bright Magenta", "#F03AF0"), ("Neon Pink", "#FF4FB0"), ("Electric Purple", "#A52FF0"), ("Neon Green", "#4CF02A"),
        ("Bright Green", "#22C55E"), ("Electric Blue", "#1F6FFE"), ("Bright Cyan", "#00B4F0"), ("Bright Yellow", "#FFE600"),
    ]
}

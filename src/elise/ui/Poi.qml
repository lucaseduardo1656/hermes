pragma Singleton
import QtQuick
import Elise

// Presentation rules for a point of interest — the colour, glyph and wording a
// category maps to. Lived inside CarMap, which meant the POI card and the map
// layer could only exist in the same 1800-line file to share them. As a
// singleton the rules have one home and the views that use them can be split
// apart.
QtObject {
    id: root

    function color(cat) {
        switch (cat) {
        case "fuel":        return "#F57C00"
        case "charging":    return "#2E7D32"
        case "food":        return "#C2185B"
        case "supermarket": return "#1565C0"
        case "shopping":    return "#6A1B9A"
        case "bank":        return "#00695C"
        case "hospital":    return "#D32F2F"
        case "pharmacy":    return "#00897B"
        case "lodging":     return "#5D4037"
        case "worship":     return "#7B5E57"
        case "park":        return "#388E3C"
        case "education":   return "#F9A825"
        case "attraction":  return "#E64A19"
        case "beauty":      return "#AD1457"
        case "gym":         return "#283593"
        case "automotive":  return "#455A64"
        default:            return "#607D8B"   // generic place
        }
    }
    function icon(cat) {
        switch (cat) {
        case "fuel":        return "qrc:/icons/fuel.svg"
        case "charging":    return "qrc:/icons/charging.svg"
        case "food":        return "qrc:/icons/food.svg"
        case "supermarket": return "qrc:/icons/supermarket.svg"
        case "shopping":    return "qrc:/icons/shopping.svg"
        case "bank":        return "qrc:/icons/bank.svg"
        case "hospital":    return "qrc:/icons/hospital.svg"
        case "pharmacy":    return "qrc:/icons/pharmacy.svg"
        case "lodging":     return "qrc:/icons/lodging.svg"
        case "worship":     return "qrc:/icons/church.svg"
        case "park":        return "qrc:/icons/park.svg"
        case "education":   return "qrc:/icons/school.svg"
        case "attraction":  return "qrc:/icons/attraction.svg"
        case "beauty":      return "qrc:/icons/beauty.svg"
        case "gym":         return "qrc:/icons/gym.svg"
        case "automotive":  return "qrc:/icons/car.svg"
        default:            return "qrc:/icons/place.svg"
        }
    }
    function catLabel(cat) {
        switch (cat) {
        case "fuel":        return "Posto"
        case "charging":    return "Carregador"
        case "food":        return "Alimentação"
        case "supermarket": return "Mercado"
        case "shopping":    return "Loja"
        case "bank":        return "Banco"
        case "hospital":    return "Saúde"
        case "pharmacy":    return "Farmácia"
        case "lodging":     return "Hospedagem"
        case "worship":     return "Templo"
        case "park":        return "Parque"
        case "education":   return "Educação"
        case "attraction":  return "Atração"
        case "beauty":      return "Beleza"
        case "gym":         return "Academia"
        case "automotive":  return "Automotivo"
        default:            return "Local"
        }
    }

    // Human label for the fine Overture/OSM sub-category. Lived in CarMap, and
    // stayed there when label() moved here — where the bare name resolved to
    // nothing and every POI with a sub-category threw in the card.
    readonly property var subLabels: ({
        "restaurant":"Restaurante","bar":"Bar","pub":"Bar","cafe":"Café",
        "coffee_shop":"Cafeteria","fast_food_restaurant":"Fast food","bakery":"Padaria",
        "pizza_restaurant":"Pizzaria","ice_cream_shop":"Sorveteria","snack_bar":"Lanchonete",
        "churrascaria":"Churrascaria","steakhouse":"Churrascaria",
        "beauty_salon":"Salão de beleza","nail_salon":"Manicure","hair_salon":"Cabeleireiro",
        "barber":"Barbearia","spa":"Spa",
        "supermarket":"Supermercado","grocery_store":"Mercearia","convenience_store":"Conveniência",
        "pharmacy":"Farmácia","drugstore":"Farmácia",
        "hospital":"Hospital","clinic":"Clínica","doctor":"Médico","dentist":"Dentista",
        "bank":"Banco","atm":"Caixa eletrônico",
        "hotel":"Hotel","motel":"Motel","pousada":"Pousada",
        "gas_station":"Posto de combustível","clothing_store":"Loja de roupas",
        "shoe_store":"Calçados","furniture_store":"Móveis","hardware_store":"Material de construção",
        "electronics_store":"Eletrônicos","pet_store":"Pet shop","bookstore":"Livraria",
        "gym":"Academia","school":"Escola","church":"Igreja","place_of_worship":"Igreja",
        "cathedral":"Catedral","chapel":"Capela","mosque":"Mesquita","temple":"Templo",
        "park":"Parque","garden":"Jardim","playground":"Playground","beach":"Praia",
        "museum":"Museu","viewpoint":"Mirante","monument":"Monumento","art_gallery":"Galeria",
        "college_university":"Faculdade","university":"Universidade","library":"Biblioteca",
        "stadium":"Estádio","zoo":"Zoológico","theme_park":"Parque temático",
        "landmark_and_historical_building":"Ponto histórico"
    })

    function label(poi) {
        const s = poi.subcat
        if (s && s.length) {
            if (root.subLabels[s]) return root.subLabels[s]
            return s.replace(/_/g, " ").replace(/\b\w/g, function(c){ return c.toUpperCase() })
        }
        return root.catLabel(poi.category)
    }
}

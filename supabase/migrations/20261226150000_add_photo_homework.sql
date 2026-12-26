-- Homework with photos: the teacher picks a topic and a number of words, the
-- students send photos in the class chat, and the words in them are counted.
--
-- Nothing new is sent or stored for a photo: its words already travel with the
-- chat message. A photo counts for every open homework of the class that was
-- given before it and is not over.

-- The words of a topic, as meanings, so they count in every language.
CREATE TABLE private.photo_topic_words (
    topic TEXT NOT NULL,
    concept_id SMALLINT NOT NULL REFERENCES private.arena_concepts(id) ON DELETE CASCADE,
    PRIMARY KEY (topic, concept_id)
);
ALTER TABLE private.photo_topic_words ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON private.photo_topic_words FROM PUBLIC, anon, authenticated;

-- A word the bank does not know stops the migration.
INSERT INTO private.photo_topic_words (topic, concept_id)
SELECT topic.id, (SELECT term.concept_id FROM private.arena_terms AS term
                  WHERE term.language = 'en' AND term.label = word.label)
FROM (VALUES
('kitchen', 'fridge,freezer,oven,microwave,stove,gas stove,toaster,blender,kettle,rice cooker,pot,frying pan,cover,knife,fork,spoon,chopsticks,plate,bowl,cup,mug,glass,wine glass,jug,teapot,thermos,bottle,jar,tray,cutting board,faucet,apron,napkin,tablecloth,dining table,sponge,cupboard,grill,lunchbox,coaster,basket,salt,sugar,oil,flour,vinegar,sauce,spice,trash can,towel,can,straw,bucket,shelf,drawer,chair,table'),
('food', 'bread,rice,noodles,pasta,spaghetti,pizza,sandwich,hamburger,hot dog,soup,salad,steak,meat,beef,pork,chicken,ham,bacon,sausage,fish,shrimp,crab,seafood,egg,cheese,butter,yogurt,milk,cake,cookie,donut,candy,chocolate,ice cream,pancake,popcorn,jam,honey,cereal,toast,dessert,coffee,tea,juice,water,lemonade,soda,cream,jelly,curry,pickle,peanut,sauce,salt,sugar,salmon,bean'),
('fruit', 'apple,banana,orange,grape,strawberry,cherry,watermelon,melon,mango,papaya,pineapple,peach,pear,plum,lemon,lime,coconut,guava,lychee,durian,dragon fruit,avocado,carrot,potato,tomato,onion,garlic,ginger,cabbage,lettuce,spinach,broccoli,cucumber,eggplant,bell pepper,chili,pumpkin,corn,mushroom,pea,bean,leek,olive,squash,walnut,peanut,fruit,vegetable'),
('school', 'book,notebook,textbook,dictionary,pen,pencil,pencil case,eraser,ruler,marker,crayon,chalk,scissors,glue,tape,stapler,paper,notepad,sticky note,folder,backpack,bag,desk,chair,table,blackboard,whiteboard,map,globe,calculator,computer,laptop,clock,bookcase,shelf,envelope,label,stamp,brush,compass,microscope,poster,uniform,teacher,student,classmate,diary,magazine,newspaper,picture'),
('living', 'couch,armchair,chair,table,television,remote control,lamp,light,light bulb,carpet,curtain,blinds,cushion,vase,flower,picture,painting,clock,mirror,shelf,bookcase,book,fan,air conditioner,heater,fireplace,window,door,floor,wall,ceiling,stairs,potted plant,plant,speaker,telephone,candle,plug,socket,switch,doormat,basket,magazine,newspaper,piano,guitar,teapot,cup,stool,frame,telephone,calendar'),
('bedroom', 'bed,pillow,blanket,mattress,wardrobe,drawer,lamp,mirror,curtain,blinds,window,door,clock,alarm,desk,chair,carpet,fan,air conditioner,teddy bear,doll,pajamas,slipper,hanger,clothes,shelf,book,picture,cushion,light,comb,telephone,charger,heater,cupboard,laptop,headphone,box,wall,floor'),
('bathroom', 'toilet,toilet paper,bath,shower,faucet,mirror,towel,soap,shampoo,toothbrush,toothpaste,comb,brush,razor,hairdryer,sponge,washing machine,bucket,trash can,scissors,tissue,slipper,window,door,laundry,shelf,basket,mop,cup,light,cream'),
('clothes', 'shirt,T-shirt,pants,jeans,shorts,skirt,dress,jacket,coat,sweater,suit,uniform,pajamas,raincoat,swimsuit,underwear,sock,shoe,boots,sandal,slipper,sneaker,hat,cap,scarf,glove,belt,tie,glasses,sunglasses,watch,ring,necklace,bracelet,earring,handbag,backpack,wallet,umbrella,button,zipper,pocket,sleeve,collar,mask,helmet,hanger,bag,waistcoat,ribbon,handkerchief,crown,heel'),
('electronics', 'computer,laptop,tablet,telephone,television,monitor,screen,keyboard,mouse,mousepad,printer,camera,webcam,speaker,microphone,headphone,charger,cable,plug,socket,switch,battery,USB drive,remote control,calculator,fan,air conditioner,heater,fridge,microwave,toaster,blender,rice cooker,kettle,washing machine,vacuum cleaner,hairdryer,iron,lamp,light bulb,robot,clock,watch,radar'),
('street', 'car,bus,taxi,truck,bike,motorcycle,scooter,train,tram,subway,ambulance,helicopter,airplane,boat,ship,van,road,street,sidewalk,crosswalk,crossroads,traffic light,bridge,tunnel,parking,fire hydrant,building,house,shop,restaurant,bakery,bank,school,hospital,hotel,church,park,tree,bench,fountain,statue,gate,fence,license plate,tire,wheel,steering wheel,seat belt,helmet,flag,skyscraper,market,supermarket,pharmacy,tower,station,windshield,trailer,highway'),
('animals', 'animal,cat,dog,kitten,puppy,bird,fish,chicken,duck,rabbit,horse,cow,pig,goat,sheep,lamb,mule,donkey,deer,monkey,elephant,lion,tiger,bear,giraffe,zebra,leopard,wolf,fox,camel,kangaroo,gorilla,chimpanzee,rhinoceros,hedgehog,squirrel,beaver,rat,mouse,frog,turtle,snake,crocodile,butterfly,bee,ant,fly,mosquito,spider,dragonfly,wasp,parrot,owl,eagle,crow,dove,swan,peacock,penguin,sparrow,turkey,crab,shrimp,octopus,shark,whale,dolphin,clam,insect,pet,bull,calf,worm,feather,nest'),
('nature', 'tree,flower,leaf,grass,plant,rose,lily,tulip,sunflower,daisy,orchid,dandelion,bush,branch,root,seed,forest,mountain,hill,river,lake,stream,waterfall,pond,sea,ocean,beach,island,sand,stone,rock,sky,cloud,sun,moon,star,rain,rainbow,snow,sunset,sunrise,garden,park,field,farm,desert,valley,cave,cliff,volcano,mud,moss,weed,log,pine,palm,oak,potted plant,jungle,wave,shore,shell,fog,ice'),
('sport', 'ball,football,basketball,volleyball,baseball,baseball bat,tennis,badminton,racket,golf,hockey,skate,skateboard,ski,surfboard,bike,scooter,helmet,glove,sneaker,swimsuit,swimming,gym,goal,whistle,medal,trophy,toy,doll,teddy bear,puzzle,kite,balloon,chess,card,robot,drum,guitar,piano,violin,flute,trumpet,swing,playground,stadium,rope,yoga,parachute,tent'),
('tools', 'hammer,screwdriver,wrench,saw,drill,nail,screw,bolt,pump,ladder,rope,tape,glue,scissors,knife,needle,brush,broom,mop,bucket,sponge,vacuum cleaner,washing machine,iron,trash can,rag,soap,towel,basket,torch,battery,lock,key,chain,hook,fire extinguisher,lighter,plug,cable,box,tool,workbench,thermometer,rubber,wire,glove,helmet'),
('body', 'body,head,face,hair,forehead,eye,eyebrow,eyelash,ear,nose,mouth,lip,tooth,tongue,chin,jaw,cheek,beard,neck,throat,shoulder,arm,elbow,wrist,hand,finger,thumb,nail,chest,belly,back,waist,hip,leg,knee,ankle,foot,heel,skin,tattoo')
) AS topic(id, words)
CROSS JOIN LATERAL (SELECT DISTINCT part AS label FROM unnest(string_to_array(topic.words, ',')) AS part) AS word;

-- Things of a topic that have no card yet, or whose English name means something
-- else in the bank ("sink"). They only count for homework: by the English name,
-- or by the Vietnamese one in the other languages.
CREATE FUNCTION private.photo_meaning_key(p_meaning TEXT)
RETURNS TEXT LANGUAGE sql IMMUTABLE SET search_path = '' AS $function$
    SELECT regexp_replace(btrim(regexp_replace(regexp_replace(lower(normalize(p_meaning, NFC)),
        ' \(.*\)$', ''), '\s+', ' ', 'g'), ' .,!?'), '^(cái|con|chiếc) ', '');
$function$;
REVOKE ALL ON FUNCTION private.photo_meaning_key(TEXT) FROM PUBLIC, anon, authenticated;

CREATE TABLE private.photo_topic_names (
    topic TEXT NOT NULL,
    name TEXT NOT NULL,
    meaning TEXT NOT NULL,
    PRIMARY KEY (topic, name)
);
CREATE INDEX photo_topic_names_meaning_idx ON private.photo_topic_names (topic, meaning);
ALTER TABLE private.photo_topic_names ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON private.photo_topic_names FROM PUBLIC, anon, authenticated;

INSERT INTO private.photo_topic_names (topic, name, meaning)
SELECT topic.id, private.flashcard_key('en', split_part(part, '=', 1)), private.photo_meaning_key(split_part(part, '=', 2))
FROM (VALUES
('kitchen', 'sink=bồn rửa,kitchen sink=bồn rửa bát,dishwasher=máy rửa bát,range hood=máy hút mùi,cooker=bếp nấu,induction cooker=bếp từ,saucepan=nồi có cán,wok=chảo sâu lòng,ladle=cái muôi,spatula=xẻng nấu ăn,whisk=cái đánh trứng,peeler=dụng cụ gọt vỏ,grater=bàn nạo,rolling pin=cây cán bột,can opener=dụng cụ mở hộp,corkscrew=cái mở rượu,bottle opener=cái mở nắp chai,tongs=cái kẹp gắp,strainer=cái rây,colander=cái rổ,countertop=mặt bếp,counter=mặt bàn bếp,coffee maker=máy pha cà phê,coffee machine=máy pha cà phê,juicer=máy ép trái cây,mixer=máy trộn,dish rack=giá úp bát,dish soap=nước rửa bát,oven mitt=găng tay lò nướng,gas cylinder=bình gas,food container=hộp đựng thực phẩm,teaspoon=thìa cà phê,steamer=nồi hấp,scale=cái cân,kitchen scale=cân nhà bếp,mortar=cái cối,pestle=cái chày,placemat=tấm lót bàn ăn,saucer=đĩa lót cốc,pepper=hạt tiêu,salt shaker=lọ muối,pepper shaker=lọ tiêu,air fryer=nồi chiên không dầu,pressure cooker=nồi áp suất,pitcher=bình rót,plastic wrap=màng bọc thực phẩm,cutlery=bộ dao dĩa,stool=ghế đẩu'),
('food', 'muffin=bánh nướng xốp,croissant=bánh sừng bò,waffle=bánh quế,pie=bánh nướng nhân,fries=khoai tây chiên,french fries=khoai tây chiên,sushi=cơm cuộn,dumpling=sủi cảo,spring roll=nem rán,tofu=đậu phụ,pho=phở,porridge=cháo,snack=đồ ăn vặt,chips=khoai tây lát,ketchup=tương cà,mayonnaise=sốt mayonnaise,mustard=mù tạt,oil=dầu ăn,pepper=hạt tiêu,squid=mực,lobster=tôm hùm,beer=bia,wine=rượu vang,smoothie=sinh tố,ice=đá lạnh,ice cube=viên đá,nut=hạt,oat=yến mạch,lollipop=kẹo mút,chewing gum=kẹo cao su,pudding=bánh pudding,meatball=thịt viên,rice paper=bánh tráng'),
('fruit', 'apricot=quả mơ,blueberry=việt quất,raspberry=mâm xôi,blackberry=dâu đen,jackfruit=mít,rambutan=chôm chôm,longan=quả nhãn,mangosteen=măng cụt,starfruit=khế,pomegranate=quả lựu,persimmon=quả hồng,pomelo=bưởi,grapefruit=bưởi chùm,kiwi=quả kiwi,tangerine=quả quýt,mandarin=quả quýt,fig=quả sung,date=quả chà là,cauliflower=súp lơ trắng,celery=cần tây,radish=củ cải,white radish=củ cải trắng,beetroot=củ dền,taro=khoai môn,zucchini=bí ngòi,okra=đậu bắp,asparagus=măng tây,bean sprout=giá đỗ,bean sprouts=giá đỗ,scallion=hành lá,shallot=hành tím,herb=rau thơm,mint=bạc hà,basil=húng quế,coriander=rau mùi,cilantro=rau mùi,kale=cải xoăn,lemongrass=sả,turmeric=nghệ,cassava=củ sắn'),
('school', 'highlighter=bút dạ quang,pencil sharpener=gọt bút chì,sharpener=gọt bút chì,paper clip=kẹp giấy,binder clip=kẹp bướm,binder=bìa còng,protractor=thước đo góc,set square=ê ke,paintbrush=cọ vẽ,paint=màu vẽ,palette=bảng pha màu,schoolbag=cặp sách,lunch box=hộp cơm,projector=máy chiếu,classroom=lớp học,school=trường học,test tube=ống nghiệm,bulletin board=bảng tin,board=bảng,document=tài liệu,file=tập hồ sơ,rubber band=dây chun,push pin=đinh ghim,thumbtack=đinh ghim,water bottle=bình nước,library card=thẻ thư viện'),
('living', 'tv stand=kệ tivi,cabinet=tủ,chandelier=đèn chùm,router=bộ phát wifi,game controller=tay cầm chơi game,game console=máy chơi game,fish tank=bể cá,aquarium=bể cá,houseplant=cây trong nhà,ashtray=gạt tàn,doorknob=tay nắm cửa,air purifier=máy lọc không khí,ottoman=ghế đôn,decoration=đồ trang trí,ornament=đồ trang trí,column=cột nhà'),
('bedroom', 'bed sheet=ga trải giường,sheet=ga trải giường,bedsheet=ga trải giường,pillowcase=vỏ gối,duvet=chăn bông,quilt=chăn bông,comforter=chăn bông,nightstand=tủ đầu giường,bedside table=tủ đầu giường,dresser=tủ ngăn kéo,dressing table=bàn trang điểm,vanity=bàn trang điểm,headboard=đầu giường,crib=nôi em bé,mosquito net=màn chống muỗi,bolster=gối ôm,stuffed animal=thú nhồi bông,bathrobe=áo choàng tắm,sleep mask=bịt mắt ngủ,lipstick=son môi,perfume=nước hoa'),
('bathroom', 'sink=bồn rửa mặt,washbasin=bồn rửa mặt,wash basin=bồn rửa mặt,shower curtain=rèm phòng tắm,conditioner=dầu xả,shower gel=sữa tắm,body wash=sữa tắm,soap dispenser=bình xà phòng,mouthwash=nước súc miệng,dental floss=chỉ nha khoa,facial cleanser=sữa rửa mặt,towel rack=giá treo khăn,towel rail=giá treo khăn,bath mat=thảm phòng tắm,toilet seat=bệ ngồi bồn cầu,plunger=cây thông bồn cầu,drain=lỗ thoát nước,tile=gạch men,cotton swab=tăm bông,cotton pad=bông tẩy trang,nail clipper=bấm móng tay,nail clippers=bấm móng tay,hairbrush=lược chải tóc,water heater=bình nóng lạnh,bathrobe=áo choàng tắm,deodorant=lăn khử mùi,cabinet=tủ,lotion=sữa dưỡng thể'),
('clothes', 'blouse=áo sơ mi nữ,hoodie=áo nỉ có mũ,sweatshirt=áo nỉ,cardigan=áo khoác len,vest=áo gi lê,blazer=áo vest,leggings=quần bó,overalls=quần yếm,sweatpants=quần thể thao,tights=quần tất,stocking=tất dài,bra=áo ngực,flip-flops=dép xỏ ngón,flip flops=dép xỏ ngón,loafer=giày lười,shoelace=dây giày,brooch=ghim cài áo,hair clip=kẹp tóc,hairband=băng đô,headband=băng đô,suitcase=va li,wristwatch=đồng hồ đeo tay,beanie=mũ len,ao dai=áo dài,buckle=khóa thắt lưng,hood=mũ áo,jewelry=trang sức'),
('electronics', 'power bank=sạc dự phòng,adapter=củ sạc,router=bộ phát wifi,projector=máy chiếu,game controller=tay cầm chơi game,game console=máy chơi game,smartwatch=đồng hồ thông minh,hard drive=ổ cứng,memory card=thẻ nhớ,power strip=ổ cắm điện kéo dài,extension cord=ổ cắm điện kéo dài,scanner=máy quét,radio=đài,drone=máy bay không người lái,tripod=chân máy ảnh,air fryer=nồi chiên không dầu,computer case=thùng máy tính,cpu=bộ xử lý,laptop stand=giá đỡ laptop,induction cooker=bếp từ,air purifier=máy lọc không khí,wire=dây điện'),
('street', 'streetlight=đèn đường,street light=đèn đường,street lamp=đèn đường,lamppost=cột đèn,traffic sign=biển báo giao thông,road sign=biển báo giao thông,sign=biển báo,signboard=biển hiệu,billboard=biển quảng cáo,traffic cone=cọc tiêu giao thông,bus stop=trạm xe buýt,pedestrian=người đi bộ,driver=tài xế,manhole cover=nắp cống,manhole=nắp cống,curb=lề đường,lane=làn đường,power line=dây điện,utility pole=cột điện,overpass=cầu vượt,roundabout=vòng xoay,trash bin=thùng rác,headlight=đèn pha,taillight=đèn hậu,side mirror=gương chiếu hậu,rearview mirror=gương chiếu hậu,bumper=cản xe,hood=nắp ca-pô,car door=cửa xe,cafe=quán cà phê,balcony=ban công,roof=mái nhà,windshield wiper=cần gạt nước,handlebar=tay lái,saddle=yên xe,pedal=bàn đạp'),
('animals', 'hen=gà mái,rooster=gà trống,chick=gà con,goose=con ngỗng,duckling=vịt con,buffalo=con trâu,water buffalo=con trâu,hamster=chuột hamster,lizard=thằn lằn,gecko=thạch sùng,goldfish=cá vàng,snail=ốc sên,caterpillar=sâu bướm,ladybug=bọ rùa,beetle=bọ cánh cứng,grasshopper=châu chấu,cricket=con dế,cockroach=con gián,moth=bướm đêm,scorpion=bọ cạp,centipede=con rết,panda=gấu trúc,koala=gấu túi,hippo=hà mã,hippopotamus=hà mã,raccoon=gấu mèo,otter=rái cá,seal=hải cẩu,jellyfish=con sứa,starfish=sao biển,lobster=tôm hùm,squid=con mực,seagull=hải âu,pigeon=bồ câu,woodpecker=chim gõ kiến,ostrich=đà điểu,flamingo=hồng hạc,bat=con dơi,mole=chuột chũi,cheetah=báo săn,ox=con bò,pony=ngựa con,tail=cái đuôi,wing=cái cánh,paw=bàn chân thú,beak=cái mỏ,whisker=ria mép,fur=bộ lông,collar=vòng cổ,cage=cái lồng'),
('nature', 'cactus=xương rồng,bamboo=cây tre,lotus=hoa sen,cherry blossom=hoa anh đào,peach blossom=hoa đào,apricot blossom=hoa mai,hibiscus=hoa dâm bụt,lavender=hoa oải hương,marigold=cúc vạn thọ,petal=cánh hoa,stem=thân cây,trunk=thân cây,tree trunk=thân cây,bark=vỏ cây,vine=dây leo,fern=dương xỉ,mushroom=cây nấm,succulent=cây mọng nước,ivy=thường xuân,flower pot=chậu hoa,flowerpot=chậu hoa,plant pot=chậu cây,soil=đất,hedge=hàng rào cây,lawn=bãi cỏ,meadow=đồng cỏ,horizon=đường chân trời,sunlight=ánh nắng,lightning=tia chớp,pebble=sỏi,dune=cồn cát,coral=san hô,seaweed=rong biển,creek=con suối,canal=kênh đào,swamp=đầm lầy,bud=nụ hoa,thorn=cái gai,bouquet=bó hoa,puddle=vũng nước,path=lối đi'),
('sport', 'basketball hoop=rổ bóng rổ,hoop=vòng,net=cái lưới,shuttlecock=quả cầu lông,ping pong=bóng bàn,paddle=vợt bóng bàn,dumbbell=tạ tay,barbell=tạ đòn,treadmill=máy chạy bộ,yoga mat=thảm yoga,punching bag=bao cát,swimming goggles=kính bơi,goggles=kính bơi,cleats=giày đá bóng,jersey=áo đấu,bow=cây cung,arrow=mũi tên,dart=phi tiêu,dartboard=bảng phi tiêu,frisbee=đĩa ném,golf club=gậy golf,hula hoop=vòng lắc eo,toy car=ô tô đồ chơi,building blocks=khối xếp hình,blocks=khối xếp hình,lego=đồ chơi lắp ráp,slide=cầu trượt,seesaw=bập bênh,trampoline=bạt nhún,dice=xúc xắc,board game=trò chơi bàn cờ,chessboard=bàn cờ,rubik''s cube=khối rubik,spinning top=con quay,action figure=mô hình nhân vật,figurine=tượng nhỏ,stuffed animal=thú nhồi bông,toy train=tàu hỏa đồ chơi'),
('tools', 'pliers=cái kìm,axe=cái rìu,shovel=cái xẻng,spade=cái xẻng,rake=cái cào,hoe=cái cuốc,tape measure=thước dây,level=thước thủy,toolbox=hộp dụng cụ,nut=đai ốc,box cutter=dao rọc giấy,paint roller=con lăn sơn,paintbrush=cọ sơn,sandpaper=giấy nhám,file=cái giũa,chisel=cái đục,clamp=cái kẹp,wheelbarrow=xe rùa,watering can=bình tưới cây,hose=ống nước,garden hose=ống nước,dustpan=hốt rác,feather duster=chổi lông,duster=chổi lông,detergent=bột giặt,laundry detergent=nước giặt,bleach=nước tẩy,cleaning spray=bình xịt vệ sinh,spray bottle=bình xịt,cleaning cloth=khăn lau,garbage bag=túi rác,trash bag=túi rác,clothespin=kẹp quần áo,clothes hanger=móc áo,dryer=máy sấy,flashlight=đèn pin,scraper=cái nạo,sewing machine=máy khâu,thread=sợi chỉ,crowbar=xà beng,wood plank=tấm gỗ,spool=cuộn chỉ'),
('body', 'mustache=ria mép,moustache=ria mép,eyelid=mí mắt,nostril=lỗ mũi,earlobe=dái tai,temple=thái dương,palm=lòng bàn tay,fist=nắm đấm,knuckle=khớp ngón tay,toe=ngón chân,toenail=móng chân,big toe=ngón chân cái,forearm=cẳng tay,armpit=nách,thigh=đùi,calf=bắp chân,shin=ống chân,sole=lòng bàn chân,stomach=bụng,navel=rốn,belly button=rốn,rib=xương sườn,spine=cột sống,gum=nướu,wrinkle=nếp nhăn,freckle=tàn nhang,dimple=lúm đồng tiền,ponytail=tóc đuôi ngựa,bangs=tóc mái,braid=tóc tết,muscle=cơ bắp,bone=xương,scar=vết sẹo,mole=nốt ruồi')
) AS topic(id, names)
CROSS JOIN LATERAL unnest(string_to_array(topic.names, ',')) AS part;

ALTER TABLE private.learning_group_system_tasks
    ADD COLUMN photo_topic TEXT,
    ADD COLUMN reminded_at TIMESTAMPTZ,
    ADD COLUMN due_reminded_at TIMESTAMPTZ,
    ADD COLUMN result_told_at TIMESTAMPTZ,
    ADD CONSTRAINT learning_group_system_tasks_photo_check
        CHECK (photo_topic IS NULL OR (review_words IS NULL AND target_word_count <= 50));

-- What the teacher decided about a word of a student, against the topic.
CREATE TABLE private.photo_homework_marks (
    task_id UUID NOT NULL REFERENCES private.learning_group_system_tasks(id) ON DELETE CASCADE,
    student_user_id UUID NOT NULL REFERENCES public.users(id) ON DELETE CASCADE,
    word_key TEXT NOT NULL CHECK (char_length(word_key) BETWEEN 1 AND 200),
    counted BOOLEAN NOT NULL,
    PRIMARY KEY (task_id, student_user_id, word_key)
);
CREATE INDEX photo_homework_marks_student_idx ON private.photo_homework_marks (student_user_id);
ALTER TABLE private.photo_homework_marks ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON private.photo_homework_marks FROM PUBLIC, anon, authenticated;

CREATE INDEX chat_operational_messages_photo_idx
    ON public.chat_operational_messages (conversation_id, sender_id, sent_at)
    WHERE attachment_kind = 'album_image';

-- What a word in a photo means: in the language the student learns, in English,
-- by its translation, or by the last word of an English name ("office chair").
CREATE FUNCTION private.photo_word_concept(p_language TEXT, p_word TEXT, p_meaning TEXT)
RETURNS SMALLINT LANGUAGE sql STABLE SET search_path = '' AS $function$
    SELECT COALESCE(
        (SELECT hit.concept_id FROM private.word_concept(p_language, p_word) AS hit),
        (SELECT hit.concept_id FROM private.word_concept('en', p_word) AS hit WHERE p_language <> 'en'),
        (SELECT hit.concept_id FROM private.word_concept('vi', p_meaning) AS hit),
        (SELECT hit.concept_id FROM private.word_concept('en', p_meaning) AS hit),
        (SELECT hit.concept_id FROM private.word_concept('en', substring(btrim(p_word) FROM '\s(\S+)$')) AS hit
         WHERE p_language = 'en'));
$function$;
REVOKE ALL ON FUNCTION private.photo_word_concept(TEXT, TEXT, TEXT) FROM PUBLIC, anon, authenticated;

-- The thing of the topic that a word without a fitting card names, if any.
CREATE FUNCTION private.photo_topic_name(p_topic TEXT, p_language TEXT, p_word TEXT, p_meaning TEXT)
RETURNS TEXT LANGUAGE sql STABLE SET search_path = '' AS $function$
    SELECT COALESCE(
        (SELECT min(thing.meaning) FROM private.photo_topic_names AS thing
         CROSS JOIN (SELECT private.flashcard_key('en', p_word) AS key) AS word
         WHERE p_language = 'en' AND thing.topic = p_topic
           AND thing.name IN (word.key, regexp_replace(word.key, 's$', ''), regexp_replace(word.key, 'es$', ''))),
        (SELECT min(thing.meaning) FROM private.photo_topic_names AS thing
         WHERE thing.topic = p_topic AND thing.meaning = private.photo_meaning_key(p_meaning)));
$function$;
REVOKE ALL ON FUNCTION private.photo_topic_name(TEXT, TEXT, TEXT, TEXT) FROM PUBLIC, anon, authenticated;

-- Every word the students of a class have sent for a homework, once each. The
-- same thing under two names, or in two photos, is one word.
CREATE FUNCTION private.photo_homework_words(p_task private.learning_group_system_tasks, p_student UUID)
RETURNS TABLE (student_user_id UUID, word_key TEXT, word TEXT, meaning TEXT, in_topic BOOLEAN, counted BOOLEAN)
LANGUAGE sql STABLE SET search_path = '' AS $function$
    WITH sent AS MATERIALIZED (
        SELECT message.sender_id, btrim(label.value->>'word') AS word,
               btrim(label.value->>'meaning') AS meaning, min(message.sent_at) AS sent_at
        FROM public.chat_conversations AS chat
        JOIN public.chat_operational_messages AS message ON message.conversation_id = chat.id
        JOIN public.learning_group_members AS student
          ON student.group_id = p_task.group_id AND student.user_id = message.sender_id
         AND student.role = 'student' AND student.status = 'active'
        CROSS JOIN LATERAL jsonb_array_elements(message.attachment_labels) AS label
        WHERE chat.learning_group_id = p_task.group_id
          AND (p_student IS NULL OR message.sender_id = p_student)
          AND message.attachment_kind = 'album_image'
          AND message.deleted_at IS NULL AND message.moderation_state = 'visible'
          AND message.sent_at >= p_task.created_at
          AND message.sent_at <= LEAST(p_task.due_at, p_task.closed_at)
        GROUP BY 1, 2, 3
    ), known AS MATERIALIZED (
        SELECT found.*, CASE WHEN p_task.photo_topic = 'free' OR found.in_topic THEN NULL
                   ELSE private.photo_topic_name(p_task.photo_topic, found.language, found.word, found.meaning) END AS thing
        FROM (SELECT each.*, each.concept_id IN (SELECT topic.concept_id FROM private.photo_topic_words AS topic
                                                 WHERE topic.topic = p_task.photo_topic) AS in_topic
        FROM (SELECT every.*, private.photo_word_concept(every.language, every.word, every.meaning) AS concept_id
        FROM (SELECT DISTINCT profile.learning_language_code AS language, sent.word, sent.meaning
              FROM sent JOIN public.user_language_profiles AS profile ON profile.user_id = sent.sender_id) AS every
        OFFSET 0) AS each OFFSET 0) AS found
    ), keyed AS (
        SELECT DISTINCT ON (sent.sender_id, key.word_key)
               sent.sender_id, key.word_key, sent.word, sent.meaning,
               p_task.photo_topic = 'free' OR known.thing IS NOT NULL OR COALESCE(known.in_topic, false) AS in_topic
        FROM sent
        LEFT JOIN public.user_language_profiles AS profile ON profile.user_id = sent.sender_id
        LEFT JOIN known ON known.language = profile.learning_language_code
         AND known.word = sent.word AND known.meaning = sent.meaning
        CROSS JOIN LATERAL (SELECT COALESCE('n' || known.thing, 'c' || known.concept_id,
            'w' || private.flashcard_key('en', sent.word)) AS word_key) AS key
        ORDER BY sent.sender_id, key.word_key, sent.sent_at, sent.word
    )
    SELECT keyed.sender_id, keyed.word_key, keyed.word, keyed.meaning, keyed.in_topic,
           COALESCE(mark.counted, keyed.in_topic)
    FROM keyed
    LEFT JOIN private.photo_homework_marks AS mark
      ON mark.task_id = p_task.id AND mark.student_user_id = keyed.sender_id AND mark.word_key = keyed.word_key;
$function$;
REVOKE ALL ON FUNCTION private.photo_homework_words(private.learning_group_system_tasks, UUID) FROM PUBLIC, anon, authenticated;

CREATE OR REPLACE FUNCTION private.learning_group_task_words(p_task private.learning_group_system_tasks, p_student UUID)
RETURNS INTEGER LANGUAGE sql STABLE SET search_path = '' AS $function$
    SELECT CASE WHEN p_task.photo_topic IS NOT NULL THEN
        (SELECT COUNT(*)::INTEGER FROM private.photo_homework_words(p_task, p_student) AS sent WHERE sent.counted)
    WHEN p_task.review_words IS NOT NULL THEN
        CASE WHEN EXISTS (SELECT 1 FROM private.learning_group_review_done AS done
            WHERE done.task_id = p_task.id AND done.student_user_id = p_student)
            THEN p_task.target_word_count ELSE 0 END
    ELSE (SELECT COUNT(*)::INTEGER FROM private.learning_group_vocabulary_progress AS progress
        WHERE progress.group_id = p_task.group_id AND progress.student_user_id = p_student
          AND progress.first_learned_at >= p_task.created_at
          AND progress.first_learned_at <= p_task.due_at) END;
$function$;

CREATE FUNCTION private.homework_due_text(p_due_at TIMESTAMPTZ)
RETURNS TEXT LANGUAGE sql STABLE SET search_path = '' AS $function$
    SELECT to_char(p_due_at AT TIME ZONE 'Asia/Ho_Chi_Minh', 'HH24:MI DD/MM');
$function$;
REVOKE ALL ON FUNCTION private.homework_due_text(TIMESTAMPTZ) FROM PUBLIC, anon, authenticated;

CREATE FUNCTION public.create_learning_group_photo_task(
    p_group_id UUID, p_title TEXT, p_topic TEXT, p_target_word_count INTEGER, p_due_at TIMESTAMPTZ, p_request_id UUID)
RETURNS UUID LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $function$
DECLARE
    v_user UUID := (SELECT auth.uid());
    v_task private.learning_group_system_tasks%ROWTYPE;
    v_group TEXT;
BEGIN
    IF v_user IS NULL OR p_group_id IS NULL OR p_request_id IS NULL
       OR p_title IS NULL OR CHAR_LENGTH(BTRIM(p_title)) NOT BETWEEN 1 AND 120
       OR p_target_word_count IS NULL OR p_target_word_count NOT BETWEEN 1 AND 50
       OR p_due_at IS NULL OR p_due_at <= NOW() OR p_due_at > NOW() + INTERVAL '60 days'
       OR p_topic IS NULL OR (p_topic <> 'free' AND p_target_word_count > (
           SELECT count(*) FROM private.photo_topic_words AS topic WHERE topic.topic = p_topic)) THEN
        RAISE EXCEPTION 'invalid_system_task' USING ERRCODE = '22023';
    END IF;
    SELECT group_row.title INTO v_group FROM public.learning_groups AS group_row
    WHERE group_row.id = p_group_id AND group_row.status = 'active'
      AND private.is_verified_teacher(v_user)
      AND private.is_learning_group_owner_member(p_group_id, v_user)
    FOR UPDATE;
    IF v_group IS NULL THEN
        RAISE EXCEPTION 'group_not_found_or_denied' USING ERRCODE = '42501';
    END IF;
    SELECT task.* INTO v_task FROM private.learning_group_system_tasks AS task
    WHERE task.group_id = p_group_id AND task.request_id = p_request_id;
    IF FOUND THEN
        IF v_task.photo_topic IS DISTINCT FROM p_topic OR v_task.target_word_count IS DISTINCT FROM p_target_word_count
           OR v_task.title IS DISTINCT FROM BTRIM(p_title) OR v_task.due_at IS DISTINCT FROM p_due_at THEN
            RAISE EXCEPTION 'system_task_request_conflict' USING ERRCODE = '23505';
        END IF;
        RETURN v_task.id;
    END IF;
    IF (SELECT count(*) FROM private.learning_group_system_tasks AS task
        WHERE task.group_id = p_group_id AND task.photo_topic IS NOT NULL
          AND task.status = 'active' AND task.due_at > NOW()) >= 5 THEN
        RAISE EXCEPTION 'too_many_photo_tasks' USING ERRCODE = '54000';
    END IF;
    INSERT INTO private.learning_group_system_tasks (
        group_id, created_by, title, target_word_count, due_at, request_id, photo_topic
    ) VALUES (p_group_id, v_user, BTRIM(p_title), p_target_word_count, p_due_at, p_request_id, p_topic)
    RETURNING * INTO v_task;
    INSERT INTO private.learning_group_moderation_events (group_id, actor_user_id, action, reason_code, request_id)
    VALUES (p_group_id, v_user, 'system_task_created', 'teacher_created', p_request_id);
    PERFORM private.notify_user(member.user_id, 'class', 'Bài tập chụp ảnh: ' || v_group,
        v_task.title || ', ' || p_target_word_count || ' từ, hạn ' || private.homework_due_text(p_due_at) || '. Gửi ảnh vào chat lớp để nộp bài.',
        '/groups', 'photo-homework:' || v_task.id)
    FROM public.learning_group_members AS member
    WHERE member.group_id = p_group_id AND member.role = 'student' AND member.status = 'active';
    RETURN v_task.id;
END;
$function$;

-- The teacher sees every student, a student only the own row.
CREATE FUNCTION public.get_learning_group_photo_task(p_task_id UUID)
RETURNS JSONB LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = '' AS $function$
DECLARE
    v_user UUID := (SELECT auth.uid());
    v_task private.learning_group_system_tasks%ROWTYPE;
    v_owner BOOLEAN;
BEGIN
    SELECT task.* INTO v_task FROM private.learning_group_system_tasks AS task
    WHERE task.id = p_task_id AND task.photo_topic IS NOT NULL;
    IF v_user IS NULL OR NOT FOUND OR NOT private.is_learning_group_active_member(v_task.group_id, v_user) THEN
        RAISE EXCEPTION 'group_not_found_or_denied' USING ERRCODE = '42501';
    END IF;
    v_owner := private.is_learning_group_owner_member(v_task.group_id, v_user);
    RETURN jsonb_build_object(
        'task_id', v_task.id, 'topic', v_task.photo_topic, 'target_word_count', v_task.target_word_count,
        'due_at', v_task.due_at, 'open', v_task.status = 'active' AND v_task.due_at > NOW(), 'is_owner', v_owner,
        'students', (
            WITH words AS MATERIALIZED (
                SELECT sent.* FROM private.photo_homework_words(v_task, CASE WHEN v_owner THEN NULL ELSE v_user END) AS sent
            )
            SELECT COALESCE(jsonb_agg(jsonb_build_object(
                'user_id', student.user_id, 'display_name', profile.display_name,
                'word_count', (SELECT count(*) FROM words WHERE words.student_user_id = student.user_id AND words.counted),
                'words', (SELECT COALESCE(jsonb_agg(jsonb_build_object('key', words.word_key, 'word', words.word,
                        'meaning', words.meaning, 'in_topic', words.in_topic, 'counted', words.counted)
                        ORDER BY words.counted DESC, lower(words.word)), '[]'::JSONB)
                    FROM words WHERE words.student_user_id = student.user_id)
            ) ORDER BY profile.display_name, student.user_id), '[]'::JSONB)
            FROM public.learning_group_members AS student
            JOIN public.users AS profile ON profile.id = student.user_id
            WHERE student.group_id = v_task.group_id AND student.role = 'student' AND student.status = 'active'
              AND (v_owner OR student.user_id = v_user)));
END;
$function$;

-- The teacher counts a word the app left out, or takes one out.
CREATE FUNCTION public.mark_learning_group_photo_word(p_task_id UUID, p_student_user_id UUID, p_word_key TEXT, p_counted BOOLEAN)
RETURNS BOOLEAN LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $function$
DECLARE
    v_user UUID := (SELECT auth.uid());
    v_task private.learning_group_system_tasks%ROWTYPE;
BEGIN
    SELECT task.* INTO v_task FROM private.learning_group_system_tasks AS task
    WHERE task.id = p_task_id AND task.photo_topic IS NOT NULL;
    IF v_user IS NULL OR NOT FOUND OR NOT private.is_verified_teacher(v_user)
       OR NOT private.is_learning_group_owner_member(v_task.group_id, v_user) THEN
        RAISE EXCEPTION 'group_not_found_or_denied' USING ERRCODE = '42501';
    END IF;
    IF p_counted IS NULL OR NOT EXISTS (
        SELECT 1 FROM private.photo_homework_words(v_task, p_student_user_id) AS sent
        WHERE p_student_user_id IS NOT NULL AND sent.word_key = p_word_key) THEN
        RAISE EXCEPTION 'invalid_photo_word' USING ERRCODE = '22023';
    END IF;
    INSERT INTO private.photo_homework_marks (task_id, student_user_id, word_key, counted)
    VALUES (p_task_id, p_student_user_id, p_word_key, p_counted)
    ON CONFLICT (task_id, student_user_id, word_key) DO UPDATE SET counted = EXCLUDED.counted;
    RETURN p_counted;
END;
$function$;

-- One notice to everybody who is still short of words.
CREATE FUNCTION private.tell_short_of_photos(p_task private.learning_group_system_tasks, p_title TEXT)
RETURNS INTEGER LANGUAGE sql SET search_path = '' AS $function$
    WITH short AS (
        SELECT student.user_id, COALESCE(sent.words, 0) AS words
        FROM public.learning_group_members AS student
        LEFT JOIN (SELECT word.student_user_id, count(*)::INTEGER AS words
                   FROM private.photo_homework_words(p_task, NULL) AS word
                   WHERE word.counted GROUP BY 1) AS sent ON sent.student_user_id = student.user_id
        WHERE student.group_id = p_task.group_id AND student.role = 'student' AND student.status = 'active'
          AND COALESCE(sent.words, 0) < p_task.target_word_count
    ), told AS MATERIALIZED (
        SELECT private.notify_user(short.user_id, 'class', p_title || p_task.title,
            'Bạn có ' || short.words || '/' || p_task.target_word_count || ' từ, hạn ' || private.homework_due_text(p_task.due_at) || '. Gửi thêm ảnh vào chat lớp cho đủ nhé.',
            '/groups', 'photo-homework:' || p_task.id)
        FROM short
    )
    SELECT count(*)::INTEGER FROM told;
$function$;
REVOKE ALL ON FUNCTION private.tell_short_of_photos(private.learning_group_system_tasks, TEXT) FROM PUBLIC, anon, authenticated;

-- The teacher reminds, at most once an hour.
CREATE FUNCTION public.remind_learning_group_photo_task(p_task_id UUID)
RETURNS INTEGER LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $function$
DECLARE
    v_user UUID := (SELECT auth.uid());
    v_task private.learning_group_system_tasks%ROWTYPE;
    v_count INTEGER;
BEGIN
    SELECT task.* INTO v_task FROM private.learning_group_system_tasks AS task
    WHERE task.id = p_task_id AND task.photo_topic IS NOT NULL
    FOR UPDATE;
    IF v_user IS NULL OR NOT FOUND OR NOT private.is_verified_teacher(v_user)
       OR NOT private.is_learning_group_owner_member(v_task.group_id, v_user) THEN
        RAISE EXCEPTION 'group_not_found_or_denied' USING ERRCODE = '42501';
    END IF;
    IF v_task.status <> 'active' OR v_task.due_at <= NOW() THEN
        RAISE EXCEPTION 'photo_task_over' USING ERRCODE = '55000';
    END IF;
    IF v_task.reminded_at > NOW() - INTERVAL '1 hour' THEN
        RAISE EXCEPTION 'reminded_recently' USING ERRCODE = '54000';
    END IF;
    v_count := private.tell_short_of_photos(v_task, 'Còn thiếu ảnh: ');
    IF v_count > 0 THEN
        UPDATE private.learning_group_system_tasks SET reminded_at = NOW() WHERE id = p_task_id;
    END IF;
    RETURN v_count;
END;
$function$;

-- Another deadline for homework of any kind that is not closed. One that is over
-- opens again, and photos sent in between count.
CREATE FUNCTION public.set_learning_group_task_deadline(p_task_id UUID, p_due_at TIMESTAMPTZ)
RETURNS BOOLEAN LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $function$
DECLARE
    v_user UUID := (SELECT auth.uid());
    v_task private.learning_group_system_tasks%ROWTYPE;
    v_group TEXT;
BEGIN
    -- The group first, as when giving homework, so that two calls cannot both pass the limit.
    SELECT group_row.title INTO v_group FROM public.learning_groups AS group_row
    WHERE group_row.id = (SELECT task.group_id FROM private.learning_group_system_tasks AS task WHERE task.id = p_task_id)
      AND group_row.status = 'active' AND private.is_verified_teacher(v_user)
      AND private.is_learning_group_owner_member(group_row.id, v_user)
    FOR UPDATE;
    IF v_user IS NULL OR v_group IS NULL THEN
        RAISE EXCEPTION 'group_not_found_or_denied' USING ERRCODE = '42501';
    END IF;
    IF p_due_at IS NULL OR p_due_at <= NOW() OR p_due_at > NOW() + INTERVAL '60 days' THEN
        RAISE EXCEPTION 'invalid_deadline' USING ERRCODE = '22023';
    END IF;
    SELECT task.* INTO v_task FROM private.learning_group_system_tasks AS task WHERE task.id = p_task_id FOR UPDATE;
    IF v_task.status <> 'active' THEN
        RAISE EXCEPTION 'photo_task_over' USING ERRCODE = '55000';
    END IF;
    IF v_task.due_at = p_due_at THEN RETURN TRUE; END IF;
    IF v_task.due_at <= NOW() AND (v_task.photo_topic IS NOT NULL OR v_task.review_words IS NOT NULL)
       AND (SELECT count(*) FROM private.learning_group_system_tasks AS task
            WHERE task.group_id = v_task.group_id AND task.status = 'active' AND task.due_at > NOW()
              AND (task.photo_topic IS NOT NULL) = (v_task.photo_topic IS NOT NULL)
              AND (task.review_words IS NOT NULL) = (v_task.review_words IS NOT NULL)) >= 5 THEN
        RAISE EXCEPTION '%', CASE WHEN v_task.photo_topic IS NOT NULL THEN 'too_many_photo_tasks' ELSE 'too_many_reviews' END
            USING ERRCODE = '54000';
    END IF;
    UPDATE private.learning_group_system_tasks
    SET due_at = p_due_at, updated_at = NOW(), due_reminded_at = NULL, result_told_at = NULL
    WHERE id = p_task_id;
    PERFORM private.notify_user(member.user_id, 'class', 'Đổi hạn nộp: ' || v_group,
        v_task.title || ', hạn mới ' || private.homework_due_text(p_due_at) || '.', '/groups',
        CASE WHEN v_task.photo_topic IS NOT NULL THEN 'photo-homework:' ELSE 'group-deadline:' END || v_task.id)
    FROM public.learning_group_members AS member
    WHERE member.group_id = v_task.group_id AND member.role = 'student' AND member.status = 'active';
    RETURN TRUE;
END;
$function$;

-- Every ten minutes: who is short hears about the deadline a day before it, and
-- the teacher gets the result after it. Each once per deadline.
CREATE FUNCTION private.run_photo_homework_deadlines()
RETURNS VOID LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $function$
DECLARE
    v_task private.learning_group_system_tasks%ROWTYPE;
BEGIN
    FOR v_task IN
        SELECT task.* FROM private.learning_group_system_tasks AS task
        JOIN public.learning_groups AS group_row ON group_row.id = task.group_id AND group_row.status = 'active'
        WHERE task.photo_topic IS NOT NULL AND task.status = 'active' AND task.due_reminded_at IS NULL
          AND task.due_at > NOW() AND task.due_at <= NOW() + INTERVAL '1 day'
          -- Not right after the homework, or after the teacher's own reminder.
          AND GREATEST(task.created_at, task.reminded_at) <= NOW() - INTERVAL '6 hours'
        FOR UPDATE OF task SKIP LOCKED
    LOOP
        PERFORM private.tell_short_of_photos(v_task, 'Sắp hết hạn: ');
        UPDATE private.learning_group_system_tasks SET due_reminded_at = NOW() WHERE id = v_task.id;
    END LOOP;
    FOR v_task IN
        SELECT task.* FROM private.learning_group_system_tasks AS task
        JOIN public.learning_groups AS group_row ON group_row.id = task.group_id AND group_row.status = 'active'
        WHERE task.photo_topic IS NOT NULL AND task.status = 'active' AND task.result_told_at IS NULL
          AND task.due_at <= NOW()
        FOR UPDATE OF task SKIP LOCKED
    LOOP
        PERFORM private.notify_user(v_task.created_by, 'class', 'Đã hết hạn: ' || v_task.title,
            (SELECT count(*) FILTER (WHERE sent.words >= v_task.target_word_count) || '/' || count(*)
             FROM public.learning_group_members AS student
             LEFT JOIN (SELECT word.student_user_id, count(*) AS words FROM private.photo_homework_words(v_task, NULL) AS word
                        WHERE word.counted GROUP BY 1) AS sent ON sent.student_user_id = student.user_id
             WHERE student.group_id = v_task.group_id AND student.role = 'student' AND student.status = 'active')
            || ' bạn đủ ' || v_task.target_word_count || ' từ. Mở lớp để xem ai còn thiếu, hoặc gia hạn.',
            '/groups', 'photo-homework:' || v_task.id);
        UPDATE private.learning_group_system_tasks SET result_told_at = NOW() WHERE id = v_task.id;
    END LOOP;
END;
$function$;
REVOKE ALL ON FUNCTION private.run_photo_homework_deadlines() FROM PUBLIC, anon, authenticated;
SELECT cron.schedule('photo-homework-deadlines', '*/10 * * * *', 'SELECT private.run_photo_homework_deadlines();');

DROP FUNCTION public.list_learning_group_system_tasks(UUID);
CREATE FUNCTION public.list_learning_group_system_tasks(p_group_id UUID)
RETURNS TABLE (task_id UUID, title TEXT, target_word_count INTEGER, due_at TIMESTAMPTZ, task_status TEXT,
    created_at TIMESTAMPTZ, learned_word_count INTEGER, mastery_percent INTEGER, progress_status TEXT,
    sharing_enabled BOOLEAN, assigned_student_count INTEGER, completed_student_count INTEGER,
    review_words TEXT[], photo_topic TEXT)
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = '' AS $function$
DECLARE v_user UUID := (SELECT auth.uid());
BEGIN
    IF v_user IS NULL OR NOT private.is_learning_group_active_member(p_group_id, v_user) THEN
        RAISE EXCEPTION 'group_not_found_or_denied' USING ERRCODE = '42501';
    END IF;
    RETURN QUERY
    SELECT task.id, task.title, task.target_word_count, task.due_at, task.status, task.created_at,
           -- 12 of 10 words is worth showing for photos.
           CASE WHEN mine.role <> 'student' THEN 0 WHEN task.photo_topic IS NOT NULL THEN my_progress.words
               ELSE LEAST(my_progress.words, task.target_word_count) END,
           CASE WHEN mine.role = 'student'
               THEN LEAST(100, FLOOR(100.0 * my_progress.words / task.target_word_count)::INT) ELSE 0 END,
           CASE
               WHEN mine.role <> 'student' THEN 'owner_view'
               WHEN task.review_words IS NULL AND task.photo_topic IS NULL
                    AND NOT COALESCE(share.enabled, FALSE) THEN 'sharing_off'
               WHEN my_progress.words >= task.target_word_count THEN 'completed'
               WHEN task.status = 'closed' OR task.due_at < NOW() THEN 'overdue'
               WHEN my_progress.words > 0 THEN 'in_progress'
               ELSE 'not_started'
           END,
           CASE WHEN mine.role = 'student' THEN COALESCE(share.enabled, FALSE) ELSE FALSE END,
           totals.assigned_count, totals.completed_count, task.review_words, task.photo_topic
    FROM private.learning_group_system_tasks AS task
    JOIN public.learning_group_members AS mine
      ON mine.group_id = task.group_id AND mine.user_id = v_user AND mine.status = 'active'
    LEFT JOIN private.learning_group_vocabulary_shares AS share
      ON share.group_id = task.group_id AND share.student_user_id = v_user
    -- OFFSET 0: count once, though it is read several times above.
    CROSS JOIN LATERAL (SELECT private.learning_group_task_words(task, v_user) AS words OFFSET 0) AS my_progress
    CROSS JOIN LATERAL (
        SELECT COUNT(*)::INT AS assigned_count,
               -- Only the teacher is shown the total, and the whole class asks often.
               CASE WHEN task.photo_topic IS NOT NULL AND mine.role = 'student' THEN 0
               WHEN task.photo_topic IS NOT NULL THEN (
                   SELECT COUNT(*)::INT FROM (
                       SELECT 1 FROM private.photo_homework_words(task, NULL) AS sent WHERE sent.counted
                       GROUP BY sent.student_user_id HAVING COUNT(*) >= task.target_word_count) AS done)
               ELSE COUNT(*) FILTER (WHERE task.photo_topic IS NULL
                   AND private.learning_group_task_words(task, student.user_id) >= task.target_word_count)::INT END AS completed_count
        FROM public.learning_group_members AS student
        WHERE student.group_id = task.group_id AND student.role = 'student' AND student.status = 'active'
    ) AS totals
    WHERE task.group_id = p_group_id
    ORDER BY CASE WHEN task.status = 'active' THEN 0 ELSE 1 END, task.due_at, task.created_at DESC, task.id;
END;
$function$;

REVOKE ALL ON FUNCTION public.create_learning_group_photo_task(UUID, TEXT, TEXT, INTEGER, TIMESTAMPTZ, UUID),
    public.set_learning_group_task_deadline(UUID, TIMESTAMPTZ),
    public.get_learning_group_photo_task(UUID), public.mark_learning_group_photo_word(UUID, UUID, TEXT, BOOLEAN),
    public.remind_learning_group_photo_task(UUID), public.list_learning_group_system_tasks(UUID)
    FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.create_learning_group_photo_task(UUID, TEXT, TEXT, INTEGER, TIMESTAMPTZ, UUID),
    public.set_learning_group_task_deadline(UUID, TIMESTAMPTZ),
    public.get_learning_group_photo_task(UUID), public.mark_learning_group_photo_word(UUID, UUID, TEXT, BOOLEAN),
    public.remind_learning_group_photo_task(UUID), public.list_learning_group_system_tasks(UUID)
    TO authenticated;
